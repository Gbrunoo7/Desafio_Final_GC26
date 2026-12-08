from fastapi.testclient import TestClient

from app.errors import DataSourceError
from app.services.weather import WeatherUnavailableError
from tests.helpers import request_payload

from app.main import app
from app.services.planner import AI_FALLBACK_NOTE

client = TestClient(app)


class FakeLLM:
    def __init__(self, answer: str | Exception):
        self.answer = answer
        self.prompts: list[str] = []

    async def complete(self, prompt: str) -> str:
        self.prompts.append(prompt)
        if isinstance(self.answer, Exception):
            raise self.answer
        return self.answer


def post(**overrides):
    return client.post("/itineraries", json=request_payload(**overrides))


def test_creates_itinerary_by_rules_without_ai():
    response = post(text="Quero um museu e depois um café")

    assert response.status_code == 200
    body = response.json()
    assert body["selection_method"] == "regras"
    assert 1 <= len(body["stops"]) <= 5
    ids = [stop["place"]["id_origem"] for stop in body["stops"]]
    assert len(ids) == len(set(ids))
    assert body["visit_minutes"] == sum(s["visit_minutes"] for s in body["stops"])
    assert body["travel_minutes"] is None
    assert body["estimated_minutes"] == body["visit_minutes"]
    assert body["estimated_cost"] <= 100
    assert body["weather"]["available"] is True
    assert all(stop["justification"] for stop in body["stops"])
    # Sem IA configurada não é falha: nada de aviso de indisponibilidade.
    assert AI_FALLBACK_NOTE not in body["notes"]


def test_respects_max_stops_and_rejected_feedback():
    response = post(max_stops=2, feedback_rejeitados=["mc_espaco_1045"])

    stops = response.json()["stops"]
    assert len(stops) == 2
    assert "mc_espaco_1045" not in [s["place"]["id_origem"] for s in stops]


def test_low_rain_probability_keeps_open_air_places(backends):
    backends.forecast = {"weather_code": 51, "precipitation_probability_max": 24}

    stops = post(max_stops=5).json()["stops"]

    assert any(stop["place"]["ambiente"] == "aberto" for stop in stops)


def test_high_rain_probability_removes_open_air_places(backends):
    backends.forecast = {"weather_code": 3, "precipitation_probability_max": 70}

    stops = post().json()["stops"]

    assert stops
    assert all(stop["place"]["ambiente"] != "aberto" for stop in stops)


def test_museum_and_its_exhibition_are_one_stop():
    body = post(text="quero ver arte", max_stops=5).json()

    all_ids = [
        place["id_origem"]
        for stop in body["stops"]
        for place in [stop["place"], *stop["same_venue"]]
    ]
    assert len(all_ids) == len(set(all_ids))
    margs_stops = [
        stop
        for stop in body["stops"]
        if "mc_espaco_1045" in [stop["place"]["id_origem"], *[p["id_origem"] for p in stop["same_venue"]]]
    ]
    assert len(margs_stops) <= 1
    if margs_stops:
        assert margs_stops[0]["place"]["id_origem"] == "mc_evento_ex_19"


def test_unknown_price_is_reported_not_zeroed():
    body = post(max_stops=5, preferences=["mercado"]).json()

    market = [s for s in body["stops"] if s["place"]["id_origem"] == "osm_node_ex_12"]
    assert market and market[0]["estimated_cost"] is None
    assert body["cost_unknown_stops"] >= 1
    assert any("Mercado Público" in note for note in body["notes"])


def test_transport_adds_travel_time():
    body = post(transport="a_pe").json()

    assert body["transport"] == "a_pe"
    assert body["travel_minutes"] > 0
    assert body["estimated_minutes"] == body["visit_minutes"] + body["travel_minutes"]
    assert all(stop["travel_minutes"] is not None for stop in body["stops"])


def test_rain_removes_open_air_places(backends):
    backends.forecast = {"weather_code": 63}

    stops = post().json()["stops"]

    assert stops
    assert all(stop["place"]["ambiente"] != "aberto" for stop in stops)


def test_weather_failure_falls_back_without_rain_filter(backends):
    backends.forecast = WeatherUnavailableError()

    response = post()

    assert response.status_code == 200
    assert response.json()["weather"] == {"available": False}


def test_accessibility_required_removes_unconfirmed_places():
    stops = post(accessible=True).json()["stops"]

    for stop in stops:
        assert stop["place"]["acessibilidade"]["selo"] != "nao_informada"
        assert stop["place"]["acessibilidade"]["tem_rampa"] != "nao"


def test_event_outside_date_is_not_suggested():
    ids = [s["place"]["id_origem"] for s in post(max_stops=5).json()["stops"]]
    assert "mc_evento_ex_21" not in ids  # peça só em dezembro


def test_no_eligible_place_returns_404(backends):
    backends.places = []

    response = post()

    assert response.status_code == 404


def test_data_source_failure_returns_502_without_details(backends):
    backends.places = DataSourceError("senha=segredo")

    response = post()

    assert response.status_code == 502
    assert "segredo" not in response.text


def test_ai_selection_is_used_when_valid(backends):
    backends.llm = FakeLLM(
        '{"stops": [{"id_origem": "mc_espaco_1045", "justificativa": "Arte no centro."},'
        ' {"id_origem": "osm_node_ex_13", "justificativa": "Café ao lado."}]}'
    )

    body = post(text="arte e café").json()

    assert body["selection_method"] == "ia"
    ids = [s["place"]["id_origem"] for s in body["stops"]]
    # As duas da IA vêm primeiro, na ordem dela; a terceira é completada pelas regras.
    assert ids[:2] == ["mc_espaco_1045", "osm_node_ex_13"]
    assert len(ids) == 3
    assert body["stops"][0]["justification"] == "Arte no centro."
    assert "arte e café" in backends.llm.prompts[0]


def test_invented_place_from_ai_falls_back_to_rules(backends):
    backends.llm = FakeLLM('{"stops": [{"id_origem": "lugar_inventado"}]}')

    body = post().json()

    assert body["selection_method"] == "regras"
    assert body["stops"]
    assert AI_FALLBACK_NOTE in body["notes"]


def test_ai_over_budget_falls_back_to_rules(backends):
    backends.llm = FakeLLM(
        '{"stops": [{"id_origem": "osm_node_ex_16"}, {"id_origem": "osm_node_ex_17"}]}'
    )

    body = post(budget=60).json()

    assert body["selection_method"] == "regras"
    assert body["estimated_cost"] <= 60


def test_ai_provider_error_falls_back_to_rules(backends):
    backends.llm = FakeLLM(RuntimeError("timeout"))

    response = post()

    assert response.status_code == 200
    assert response.json()["selection_method"] == "regras"
    assert AI_FALLBACK_NOTE in response.json()["notes"]


def test_unexpected_error_returns_generic_500(backends):
    backends.places = RuntimeError("detalhe interno")
    unsafe_client = TestClient(app, raise_server_exceptions=False)

    response = unsafe_client.post("/itineraries", json=request_payload())

    assert response.status_code == 500
    assert response.json() == {"detail": "erro interno"}
