import pytest

from app.services.ai import AISelectionError, load_prompt_template, validate_ai_selection
from tests.test_filters import make_place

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
