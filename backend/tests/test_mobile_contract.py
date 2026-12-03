"""Contrato com o app Flutter (T4).

Reproduz os payloads como `mobile/lib/models/itinerary.dart` os serializa:
campos opcionais vão como `null` explícito, a troca envia `candidates: []`
e as paradas voltam ao backend exatamente como vieram em `stops`.
"""

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)

STOP_KEYS = {
    "place",
    "same_venue",
    "justification",
    "estimated_cost",
    "visit_minutes",
    "travel_minutes",
    "distance_from_previous_km",
}
SUMMARY_KEYS = {
    "itinerary_id",
    "stops",
    "estimated_cost",
    "cost_unknown_stops",
    "visit_minutes",
    "travel_minutes",
    "estimated_minutes",
    "total_distance_km",
    "transport",
    "notes",
}
WEATHER_KEYS = {
    "available",
    "date",
    "weather_code",
    "temperature_max",
    "temperature_min",
    "precipitation_probability_max",
}


def app_request(**overrides) -> dict:
    """Mesmo formato de `ItineraryRequest.toJson()` no Flutter."""
    data = {
        "location": {"latitude": -30.0308, "longitude": -51.23},
        "date": "2026-11-28",
        "preferences": [],
        "budget": 100.0,
        "accessible": False,
        "max_stops": 3,
        "text": None,
        "feedback_rejeitados": [],
        "feedback_aprovados": [],
        "transport": None,
    }
    data.update(overrides)
    return data


def test_itinerary_response_has_every_field_the_app_reads():
    response = client.post("/itineraries", json=app_request())

    assert response.status_code == 200
    body = response.json()
    assert SUMMARY_KEYS | {"weather", "selection_method"} <= body.keys()
    assert WEATHER_KEYS <= body["weather"].keys()
    assert body["stops"]
    for stop in body["stops"]:
        assert STOP_KEYS <= stop.keys()


def test_app_transport_values_are_accepted():
    for transport in ("a_pe", "bicicleta", "transporte_publico", "carro"):
        response = client.post("/itineraries", json=app_request(transport=transport))
        assert response.status_code == 200, transport
        assert response.json()["transport"] == transport


def test_replace_round_trip_with_stops_echoed_by_the_app():
    original = app_request(transport="a_pe")
    created = client.post("/itineraries", json=original).json()
    stops = created["stops"]

    response = client.post(
        "/itineraries/stops/replace",
        json={
            "original_request": original,
            "current_stops": stops,
            "candidates": [],
            "stop_index": 0,
            "reason": None,
        },
    )

    assert response.status_code == 200
    body = response.json()
    assert SUMMARY_KEYS | {"replaced_index"} <= body.keys()
    assert body["replaced_index"] == 0
    assert len(body["stops"]) == len(stops)
    assert body["stops"][0]["place"]["id_origem"] != stops[0]["place"]["id_origem"]
    assert [s["place"]["id_origem"] for s in body["stops"][1:]] == [
        s["place"]["id_origem"] for s in stops[1:]
    ]


def test_errors_carry_detail_string_the_app_displays(backends):
    backends.places = []

    response = client.post("/itineraries", json=app_request())

    assert response.status_code == 404
    assert isinstance(response.json()["detail"], str)
