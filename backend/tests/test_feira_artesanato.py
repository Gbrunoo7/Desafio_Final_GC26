"""Pedidos de feira e artesanato chegam às preferências e casam com a base."""

from app.services.itinerary import infer_preferences, matches_preferences
from tests.helpers import make_place


def test_craft_request_matches_mapa_area_tag():
    atelier = make_place("mc_1", categoria="espaco cultural", tags_extras=["area=Artesanato"])
    cafe = make_place("osm_1", categoria="cafeteria", tags_extras=[])

    preferences = infer_preferences("quero ver artesanato e tomar um café", [atelier, cafe])

    assert "artesanato" in preferences
    assert matches_preferences(atelier, ["artesanato"])
    assert not matches_preferences(cafe, ["artesanato"])


def test_fair_words_map_to_fair_category():
    fair = make_place("osm_2", categoria="feira")

    assert infer_preferences("bora no brique domingo", [fair]) == ["feira"]
    assert infer_preferences("tem alguma feira hoje?", [fair]) == ["feira"]
    assert infer_preferences("uma feirinha", [fair]) == ["feira"]
