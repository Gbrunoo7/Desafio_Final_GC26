from fastapi.testclient import TestClient

from app.main import app
from tests.helpers import place_payload, request_payload, stop_payload

client = TestClient(app)


def replacement_payload():
    return {
        "original_request": request_payload(preferences=["museu"], accessible=True),
        "current_stops": [stop_payload(place_payload("current-1", "Museu atual"))],
        "candidates": [place_payload("replacement-1", "Museu substituto")],
        "stop_index": 0,
        "reason": "Não quero visitar este local",
    }


def test_stateless_replace_does_not_require_saved_itinerary():
    response = client.post("/itineraries/stops/replace", json=replacement_payload())

    assert response.status_code == 200
    body = response.json()
    assert body["replaced_index"] == 0
    assert body["stops"][0]["place"]["id_origem"] == "replacement-1"
    assert body["stops"][0]["justification"]


def test_replace_rejects_index_outside_current_stops():
    payload = replacement_payload()
    payload["stop_index"] = 1

    assert client.post("/itineraries/stops/replace", json=payload).status_code == 422


def test_replace_returns_controlled_404_without_eligible_candidate(backends):
    backends.places = []
    payload = replacement_payload()
    payload["candidates"] = []

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.status_code == 404
    assert "elegível" in response.json()["detail"]


def test_replace_uses_data_source_when_app_sends_no_candidates():
    payload = replacement_payload()
    payload["candidates"] = []

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.status_code == 200
    new_place = response.json()["stops"][0]["place"]
    assert new_place["id_origem"] != "current-1"
    assert new_place["acessibilidade"]["selo"] != "nao_informada"


def test_replace_preserves_other_stops_and_recomputes_totals():
    payload = replacement_payload()
    kept = place_payload("keep-2", "Parque preservado", "parque")
    kept["valor_estimado"] = 12.5
    payload["current_stops"].append(stop_payload(kept))
    payload["current_stops"].append(stop_payload(place_payload("keep-3", "Café", "cafeteria")))

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.status_code == 200
    body = response.json()
    assert [stop["place"]["id_origem"] for stop in body["stops"]] == [
        "replacement-1",
        "keep-2",
        "keep-3",
    ]
    assert body["estimated_cost"] == 12.5
    assert body["visit_minutes"] == 180


def test_legacy_route_keeps_itinerary_id():
    response = client.post(
        "/itineraries/abc-123/stops/0/replace", json=replacement_payload()
    )

    assert response.status_code == 200
    assert response.json()["itinerary_id"] == "abc-123"


def test_legacy_route_rejects_mismatched_index():
    response = client.post(
        "/itineraries/abc-123/stops/1/replace", json=replacement_payload()
    )

    assert response.status_code == 422


def test_replace_skips_unconfirmed_accessibility_when_required():
    payload = replacement_payload()
    unknown = place_payload("unknown-1", "Museu sem informação")
    unknown["acessibilidade"]["selo"] = "nao_informada"
    payload["candidates"] = [unknown, place_payload("replacement-1", "Museu acessível")]

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.status_code == 200
    assert response.json()["stops"][0]["place"]["id_origem"] == "replacement-1"


def test_replace_does_not_pick_event_at_same_venue_as_other_stop():
    payload = replacement_payload()
    payload["original_request"]["preferences"] = []
    kept = place_payload("keep-museu", "Museu mantido")
    kept["latitude"], kept["longitude"] = -30.05, -51.20
    payload["current_stops"].append(stop_payload(kept))
    same_venue_event = place_payload("evento-no-museu", "Evento no museu mantido", "exposicao")
    same_venue_event.update(
        tipo="evento",
        latitude=-30.05,
        longitude=-51.20,
        agenda_evento={"inicio": "2026-11-01", "fim": "2026-12-31"},
    )
    other = place_payload("outro", "Outro lugar", "parque")
    other["latitude"] = -30.06
    payload["candidates"] = [same_venue_event, other]

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.json()["stops"][0]["place"]["id_origem"] == "outro"
