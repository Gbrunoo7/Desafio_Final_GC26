"""'Trocar' oferece outra opção do mesmo tipo e respeita o que o texto pede."""

from app.schemas import ItineraryRequest, ReplaceStopRequest
from app.services.ai import build_prompt
from app.services.itinerary import replace_stop
from tests.helpers import make_place, place_payload, request_payload, stop_payload


def at(ident, category, lat, lon=-51.2312):
    data = place_payload(ident, f"Lugar {ident}", category)
    data["latitude"], data["longitude"] = lat, lon
    return data


def replace(current_stops, candidates, index, **request):
    return replace_stop(
        ReplaceStopRequest.model_validate(
            {
                "original_request": request_payload(**request),
                "current_stops": [stop_payload(stop) for stop in current_stops],
                "candidates": candidates,
                "stop_index": index,
            }
        )
    )


def test_cafe_is_replaced_by_another_cafe_not_the_nearest_restaurant():
    museum = at("museu", "museu", -30.0294)
    cafe = at("cafe", "cafeteria", -30.0300)
    restaurant = at("rest", "restaurante", -30.0301)  # mais perto da parada trocada
    other_cafe = at("cafe2", "cafeteria", -30.0330)
    chosen = replace(
        [museum, cafe],
        [restaurant, other_cafe],
        1,
        text="Quero conhecer um museu e depois tomar um café",
    )
    assert chosen.id_origem == "cafe2"


def test_far_same_category_loses_to_what_the_text_asks_for():
    museum = at("museu", "museu", -30.0294)
    cafe = at("cafe", "cafeteria", -30.0300)
    far_museum = at("museu_longe", "museu", -30.15)  # ~13 km
    bar = at("bar", "bar", -30.0301)
    near_cafe = at("cafe2", "cafeteria", -30.0320)
    chosen = replace([museum, cafe], [far_museum, bar, near_cafe], 0, text="museu e café")
    # Sem museu perto: fica com o que o pedido cita (café), não com o bar mais perto.
    assert chosen.id_origem == "cafe2"


def test_without_text_or_same_category_prefers_a_category_not_in_the_itinerary():
    museum = at("museu", "museu", -30.0294)
    cafe = at("cafe", "cafeteria", -30.0300)
    park = at("parque", "parque", -30.0296)
    other_cafe = at("cafe2", "cafeteria", -30.0295)  # mais perto, mas repete o café
    theater = at("teatro", "teatro", -30.0297)
    chosen = replace([museum, cafe, park], [other_cafe, theater], 2)
    assert chosen.id_origem == "teatro"


def test_prompt_lists_categories_read_from_the_text():
    request = ItineraryRequest.model_validate(request_payload(text="museu e café"))
    prompt = build_prompt(request, {}, [make_place("m")], [], ["museu", "cafeteria"])
    assert "PREFERÊNCIAS: museu, cafeteria" in prompt
    assert "categoria exata" in prompt
