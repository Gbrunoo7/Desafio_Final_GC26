"""Sem candidatos, o 404 diz qual filtro esvaziou a lista (o app mostra o texto ao usuário)."""

from app.services.itinerary import explain_no_candidates
from tests.helpers import make_place, make_request

UNKNOWN_PRICE = {"custo_tipo": "nao_informado", "valor_estimado": None}
NO_ACCESS = {"acessibilidade": {"selo": "nao_informada", "tem_rampa": "nao_informado", "outros_itens": []}}


def test_no_places_at_all():
    assert "Ainda não há lugares" in explain_no_candidates([], make_request())


def test_all_places_rejected_by_feedback():
    places = [make_place("a"), make_place("b")]
    message = explain_no_candidates(places, make_request(feedback_rejeitados=["a", "b"]))
    assert "não gostei" in message


def test_accessibility_filter_is_named():
    message = explain_no_candidates([make_place("a", **NO_ACCESS)], make_request(accessible=True))
    assert "acessibilidade comprovada" in message


def test_rain_filter_is_named():
    message = explain_no_candidates([make_place("a", ambiente="aberto")], make_request(), bad_weather=True)
    assert "chuva" in message


def test_free_trip_without_known_free_place_suggests_raising_budget():
    message = explain_no_candidates([make_place("a", **UNKNOWN_PRICE)], make_request(budget=0))
    assert "entrada gratuita confirmada" in message


def test_budget_too_low_shows_value():
    message = explain_no_candidates(
        [make_place("a", custo_tipo="pago", valor_estimado=80)], make_request(budget=30)
    )
    assert "R$ 30,00" in message


def test_api_returns_reason_in_detail(backends):
    from fastapi.testclient import TestClient

    from app.main import app
    from tests.helpers import request_payload

    backends.places = [make_place("a", **UNKNOWN_PRICE)]
    response = TestClient(app).post("/itineraries", json=request_payload(budget=0))

    assert response.status_code == 404
    assert "entrada gratuita confirmada" in response.json()["detail"]


def test_rain_that_removed_free_parks_is_mentioned_with_budget():
    places = [
        make_place("parque", ambiente="aberto"),  # gratuito, mas ao ar livre
        make_place("museu", **UNKNOWN_PRICE),     # coberto, preço desconhecido
    ]
    message = explain_no_candidates(places, make_request(budget=0), bad_weather=True)
    assert message.startswith("Nenhum lugar com entrada gratuita confirmada")
    assert "previsão de chuva" in message


def test_unrelated_earlier_filter_is_not_mentioned():
    places = [make_place("parque", ambiente="aberto", **UNKNOWN_PRICE), make_place("museu", **UNKNOWN_PRICE)]
    message = explain_no_candidates(places, make_request(budget=0), bad_weather=True)
    assert "chuva" not in message
