from datetime import date

from app.schemas import ItineraryRequest, Place, ReplaceStopRequest
from app.services.itinerary import filter_candidates, is_open_on, replace_stop
from tests.test_stateless_replace import place_payload


def make_place(place_id="p1", **overrides) -> Place:
    data = place_payload(place_id, f"Lugar {place_id}")
    for key, value in overrides.items():
        data[key] = value
    return Place.model_validate(data)


def make_request(**overrides) -> ItineraryRequest:
    data = {
        "location": {"latitude": -30.0346, "longitude": -51.2177},
        "date": "2026-11-23",  # segunda-feira
        "preferences": [],
        "budget": 100,
    }
    data.update(overrides)
    return ItineraryRequest.model_validate(data)


def test_closed_on_weekday_is_removed():
    place = make_place(horario_funcionamento={"status": "estruturado", "dias": {"seg": None}})
    assert not is_open_on(place, date(2026, 11, 23))
    assert is_open_on(place, date(2026, 11, 24))


def test_unstructured_schedule_is_not_treated_as_closed():
    place = make_place(horario_funcionamento={"status": "texto_livre", "dias": None})
    assert is_open_on(place, date(2026, 11, 23))


def test_open_air_places_removed_in_bad_weather():
    outdoor = make_place("out", ambiente="aberto")
    indoor = make_place("in", ambiente="fechado")
    mixed = make_place("mix", ambiente="misto")
    result = filter_candidates([outdoor, indoor, mixed], make_request(), bad_weather=True)
    assert [p.id_origem for p in result] == ["in", "mix"]


def test_paid_without_value_removed_when_budget_is_zero():
    paid = make_place("paid", custo_tipo="pago", valor_estimado=None)
    free = make_place("free")
    result = filter_candidates([paid, free], make_request(budget=0))
    assert [p.id_origem for p in result] == ["free"]


def test_replace_respects_total_budget_of_itinerary():
    other = place_payload("keep", "Outra parada")
    other["valor_estimado"] = 80
    expensive = place_payload("expensive", "Cara")
    expensive["valor_estimado"] = 30
    cheap = place_payload("cheap", "Barata")
    cheap["valor_estimado"] = 15
    request = ReplaceStopRequest.model_validate(
        {
            "original_request": make_request(budget=100).model_dump(mode="json"),
            "current_stops": [place_payload("current", "Atual"), other],
            "candidates": [expensive, cheap],
            "stop_index": 0,
        }
    )
    assert replace_stop(request).id_origem == "cheap"


def test_replace_prefers_nearest_candidate_to_replaced_stop():
    far = place_payload("far", "Longe")
    far["latitude"], far["longitude"] = -30.10, -51.10
    near = place_payload("near", "Perto")
    near["latitude"], near["longitude"] = -30.0295, -51.2313
    request = ReplaceStopRequest.model_validate(
        {
            "original_request": make_request().model_dump(mode="json"),
            "current_stops": [place_payload("current", "Atual")],
            "candidates": [far, near],
            "stop_index": 0,
        }
    )
    assert replace_stop(request).id_origem == "near"
