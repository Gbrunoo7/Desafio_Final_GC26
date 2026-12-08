"""IA que para em 2 paradas é completada; o app sabe quando o filtro de chuva foi aplicado."""

from fastapi.testclient import TestClient

from app.main import app
from tests.helpers import request_payload
from tests.test_itinerary_api import FakeLLM

client = TestClient(app)

TWO_STOPS = (
    '{"stops": [{"id_origem": "mc_espaco_1045", "justificativa": "Arte no centro."},'
    ' {"id_origem": "osm_node_ex_13", "justificativa": "Café ao lado."}]}'
)


def post(**overrides):
    return client.post("/itineraries", json=request_payload(**overrides)).json()


def test_short_ai_answer_is_completed_to_three_stops(backends):
    backends.llm = FakeLLM(TWO_STOPS)

    body = post(text="museu e café")

    stops = body["stops"]
    assert body["selection_method"] == "ia"
    assert len(stops) == 3
    assert stops[2]["justification"]  # a parada extra também se explica
    ids = [s["place"]["id_origem"] for s in stops]
    assert len(ids) == len(set(ids))
    assert body["estimated_cost"] <= 100


def test_completion_respects_requested_max_stops(backends):
    backends.llm = FakeLLM(TWO_STOPS)

    assert len(post(text="museu e café", max_stops=2)["stops"]) == 2


def test_completion_respects_budget(backends):
    backends.llm = FakeLLM(TWO_STOPS)

    body = post(text="museu e café", budget=0)

    assert body["estimated_cost"] <= 0


def test_storm_below_threshold_is_reported_as_filtered(backends):
    backends.forecast = {"weather_code": 95, "precipitation_probability_max": 49}

    body = post(max_stops=5)

    assert body["weather"]["outdoor_filtered"] is True
    assert all(stop["place"]["ambiente"] != "aberto" for stop in body["stops"])


def test_clear_sky_is_reported_as_not_filtered():
    assert post()["weather"]["outdoor_filtered"] is False
