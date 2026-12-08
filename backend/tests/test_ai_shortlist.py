"""A lista enviada à IA é próxima do usuário, mas com variedade e com o que foi pedido."""

from collections import Counter

from app.schemas import Location
from app.services.ai import MAX_AI_CANDIDATES, MAX_AI_PER_CATEGORY, shortlist
from tests.helpers import make_place

ORIGIN = Location(latitude=-30.03, longitude=-51.23)


def near(ident, category, step):
    return make_place(ident, categoria=category, tags_extras=[], latitude=-30.03 - step * 0.0005, longitude=-51.23)


def downtown():
    """50 restaurantes e 50 praças colados no usuário; um teatro e um museu mais longe."""
    places = [near(f"r{i}", "restaurante", i) for i in range(50)]
    places += [near(f"p{i}", "parque", i) for i in range(50)]
    places += [near("teatro", "teatro", 200), near("museu", "museu", 300)]
    return places


def test_requested_category_reaches_the_ai_even_when_far():
    ids = {place.id_origem for place in shortlist(downtown(), ORIGIN, ["teatro"])}
    assert "teatro" in ids


def test_categories_are_capped_so_others_fit():
    chosen = shortlist(downtown(), ORIGIN)
    counts = Counter(place.categoria for place in chosen)
    assert len(chosen) == MAX_AI_CANDIDATES
    assert {"teatro", "museu"} <= set(counts)


def test_fills_up_when_there_are_few_categories():
    places = [near(f"r{i}", "restaurante", i) for i in range(40)]
    chosen = shortlist(places, ORIGIN)
    assert len(chosen) == MAX_AI_CANDIDATES > MAX_AI_PER_CATEGORY


def test_result_is_ordered_by_distance():
    chosen = shortlist(downtown(), ORIGIN, ["museu"])
    latitudes = [place.latitude for place in chosen]
    assert latitudes == sorted(latitudes, reverse=True)


def test_two_requested_categories_share_the_preferred_slots():
    """"museu e café": 30 cafés colados no usuário não tiram os museus do prompt."""
    places = [near(f"c{i}", "cafeteria", i) for i in range(30)]
    places += [near(f"m{i}", "museu", 300 + i) for i in range(4)]
    ids = {place.id_origem for place in shortlist(places, ORIGIN, ["museu", "cafeteria"])}
    assert {"m0", "m1", "m2", "m3"} <= ids
