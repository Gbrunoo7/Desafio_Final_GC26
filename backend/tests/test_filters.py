from datetime import date

from app.schemas import TransportMode

from app.schemas import ReplaceStopRequest
from app.services.itinerary import (
    build_stops,
    filter_candidates,
    group_same_venue,
    infer_preferences,
    is_event_on,
    is_open_on,
    plan_by_rules,
    replace_stop,
    summarize,
)
from tests.helpers import make_place, make_request, place_payload, request_payload, stop_payload


def test_closed_on_weekday_is_removed():
    place = make_place(horario_funcionamento={"status": "estruturado", "dias": {"seg": None}})
    assert not is_open_on(place, date(2026, 11, 23))
    assert is_open_on(place, date(2026, 11, 24))


def test_unstructured_schedule_is_not_treated_as_closed():
    place = make_place(horario_funcionamento={"status": "texto_livre", "dias": None})
    assert is_open_on(place, date(2026, 11, 23))


def test_event_outside_agenda_is_removed():
    event = make_place(
        "ev",
        tipo="evento",
        agenda_evento={"inicio": "2026-12-05T20:00:00-03:00", "fim": "2026-12-07T22:00:00-03:00"},
    )
    assert not is_event_on(event, date(2026, 11, 28))
    assert is_event_on(event, date(2026, 12, 6))
    assert not is_event_on(event, date(2026, 12, 8))


def test_event_with_unknown_agenda_format_is_kept():
    event = make_place("ev", tipo="evento", agenda_evento={"texto": "todo sábado"})
    assert is_event_on(event, date(2026, 11, 28))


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
            "original_request": request_payload(budget=100),
            "current_stops": [stop_payload(place_payload("current", "Atual")), stop_payload(other)],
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
            "original_request": request_payload(),
            "current_stops": [stop_payload(place_payload("current", "Atual"))],
            "candidates": [far, near],
            "stop_index": 0,
        }
    )
    assert replace_stop(request).id_origem == "near"


def test_infer_preferences_from_text_with_accents_and_synonyms():
    places = [make_place("m", categoria="museu"), make_place("p", categoria="parque")]
    found = infer_preferences("Quero ver um Museu e tomar um café", places)
    assert "museu" in found
    assert "cafeteria" in found
    assert "parque" not in found


def test_plan_by_rules_mixes_categories_and_respects_budget():
    places = [
        make_place("m1", categoria="museu", tags_extras=[]),
        make_place("m2", categoria="museu", tags_extras=[], latitude=-30.0296),
        make_place("c1", categoria="cafeteria", tags_extras=[], latitude=-30.031, valor_estimado=30),
        make_place("r1", categoria="restaurante", tags_extras=[], latitude=-30.032, valor_estimado=90),
    ]
    request = make_request(budget=50, max_stops=3)
    groups = plan_by_rules(places, request, preferences=[])
    chosen = [main for main, _, _ in groups]

    ids = [p.id_origem for p in chosen]
    assert len(ids) == 3
    assert "r1" not in ids  # estouraria o orçamento junto com o café
    assert {"c1"} <= set(ids)
    assert sum(p.valor_estimado or 0 for p in chosen) <= 50


def test_build_stops_computes_distances_and_summary():
    a = make_place("a", valor_estimado=10, duracao_media_min=30)
    b = make_place("b", latitude=-30.0394, valor_estimado=5, duracao_media_min=45)
    stops = build_stops([(a, "x", []), (b, None, [])], make_request().location)

    assert stops[1].distance_from_previous_km > 1
    assert stops[0].travel_minutes is None
    summary = summarize(stops)
    assert summary["estimated_cost"] == 15
    assert summary["cost_unknown_stops"] == 0
    assert summary["visit_minutes"] == 75
    assert summary["travel_minutes"] is None
    assert summary["estimated_minutes"] == 75
    assert any("meio de transporte" in note for note in summary["notes"])


def test_unknown_price_is_not_counted_as_free():
    known = make_place("k", valor_estimado=20)
    unknown = make_place("u", nome="Mercado", custo_tipo="nao_informado", valor_estimado=None)
    paid_unknown = make_place("pu", custo_tipo="pago", valor_estimado=None)
    free_no_value = make_place("f", custo_tipo="gratis", valor_estimado=None)

    stops = build_stops(
        [(known, None, []), (unknown, None, []), (paid_unknown, None, []), (free_no_value, None, [])],
        make_request().location,
    )

    assert [stop.estimated_cost for stop in stops] == [20, None, None, 0]
    summary = summarize(stops)
    assert summary["estimated_cost"] == 20
    assert summary["cost_unknown_stops"] == 2
    assert any("Mercado" in note and "preço" in note for note in summary["notes"])


def test_travel_time_depends_on_transport():
    far = make_place("far", latitude=-30.0796)  # ~5 km do usuário
    origin = make_request().location
    walking = build_stops([(far, None, [])], origin, TransportMode.a_pe)[0]
    driving = build_stops([(far, None, [])], origin, TransportMode.carro)[0]

    assert walking.travel_minutes > driving.travel_minutes > 0
    summary = summarize([walking], TransportMode.a_pe)
    assert summary["estimated_minutes"] == walking.visit_minutes + walking.travel_minutes
    assert summary["transport"] == TransportMode.a_pe


def test_event_at_same_venue_counts_as_one_stop():
    museum = make_place("museu", duracao_media_min=90)
    expo = make_place(
        "expo",
        tipo="evento",
        categoria="exposicao",
        agenda_evento={"inicio": "2026-11-01", "fim": "2026-12-31"},
        duracao_media_min=60,
    )
    cafe = make_place("cafe", categoria="cafeteria", latitude=-30.031)

    groups = group_same_venue([(museum, "Arte"), (expo, None), (cafe, None)])

    assert len(groups) == 2
    main, justification, extras = groups[0]
    assert main.id_origem == "expo"
    assert [p.id_origem for p in extras] == ["museu"]
    assert justification == "Arte"
    stop = build_stops(groups, make_request().location)[0]
    assert stop.visit_minutes == 90
    assert [p.id_origem for p in stop.same_venue] == ["museu"]


def test_two_fixed_places_close_together_stay_separate():
    a = make_place("a")
    b = make_place("b", latitude=-30.02945)
    assert len(group_same_venue([(a, None), (b, None)])) == 2


def test_plan_by_rules_puts_venue_event_in_same_stop():
    museum = make_place("museu", categoria="museu")
    expo = make_place(
        "expo", tipo="evento", categoria="exposicao", agenda_evento={"inicio": "2026-11-01"}
    )
    park = make_place("parque", categoria="parque", latitude=-30.036)

    groups = plan_by_rules([museum, expo, park], make_request(max_stops=2), [])

    stops = [{main.id_origem, *[p.id_origem for p in extras]} for main, _, extras in groups]
    assert len(stops) == 2
    assert {"museu", "expo"} in stops
    assert {"parque"} in stops


def test_free_trip_excludes_unknown_prices():
    from app.services.itinerary import fits_budget

    unknown = make_place("u", custo_tipo="nao_informado", valor_estimado=None)
    paid_unknown = make_place("pu", custo_tipo="pago", valor_estimado=None)
    free = make_place("f", custo_tipo="gratis", valor_estimado=None)

    assert not fits_budget(unknown, 0)
    assert not fits_budget(paid_unknown, 0)
    assert fits_budget(free, 0)
    assert fits_budget(unknown, 10)
