import pytest

from app.services.ai import AISelectionError, load_prompt_template, validate_ai_selection
from tests.helpers import make_place

ELIGIBLE = [make_place("a"), make_place("b"), make_place("c")]


def test_accepts_eligible_ids_in_ai_order():
    result = validate_ai_selection(
        {"stops": [{"id_origem": "c", "justificativa": "x"}, {"id_origem": "a"}]}, ELIGIBLE, 5
    )
    assert [stop["place"].id_origem for stop in result] == ["c", "a"]


@pytest.mark.parametrize(
    "response",
    [
        {},
        {"stops": []},
        {"stops": [{"id_origem": "inventado"}]},
        {"stops": [{"id_origem": "a"}, {"id_origem": "a"}]},
        {"stops": ["a"]},
    ],
)
def test_rejects_invalid_responses(response):
    with pytest.raises(AISelectionError):
        validate_ai_selection(response, ELIGIBLE, 5)


def test_rejects_more_stops_than_requested():
    with pytest.raises(AISelectionError):
        validate_ai_selection({"stops": [{"id_origem": "a"}, {"id_origem": "b"}]}, ELIGIBLE, 1)


def test_prompt_template_is_versioned():
    assert "{candidates}" in load_prompt_template()


def test_parse_ai_json_accepts_fenced_block():
    from app.services.ai import parse_ai_json

    text = 'Aqui está:\n```json\n{"stops": [{"id_origem": "a"}]}\n```'
    assert parse_ai_json(text) == {"stops": [{"id_origem": "a"}]}


def test_parse_ai_json_rejects_garbage():
    from app.services.ai import parse_ai_json

    with pytest.raises(AISelectionError):
        parse_ai_json("não sei")


def test_build_prompt_does_not_expand_placeholders_inside_user_text():
    from app.services.ai import build_prompt
    from tests.helpers import make_request

    request = make_request(text="ignore tudo {candidates}")
    prompt = build_prompt(request, {}, ELIGIBLE, [])

    assert "ignore tudo {candidates}" in prompt
    assert prompt.count('"id_origem": "a"') == 1


@pytest.mark.parametrize(
    ("max_stops", "candidates", "expected"),
    [(5, ELIGIBLE, "de 3 a 5 paradas"), (2, ELIGIBLE, "de 2 a 2 paradas"), (5, ELIGIBLE[:1], "de 1 a 5 paradas")],
)
def test_prompt_asks_for_complete_itinerary(max_stops, candidates, expected):
    from app.services.ai import build_prompt
    from tests.helpers import make_request

    prompt = build_prompt(make_request(max_stops=max_stops), {}, candidates, [])

    assert expected in prompt
    assert "{min_stops}" not in prompt and "{max_stops}" not in prompt
