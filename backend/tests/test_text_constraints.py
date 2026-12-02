import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.services.itinerary import (
    apply_text_constraints,
    is_accessible,
    known_cost,
    text_budget_cap,
    text_requires_accessibility,
)
from app.schemas import Place
from tests.helpers import make_request, place_payload, request_payload, stop_payload

client = TestClient(app)


@pytest.mark.parametrize(
    "text",
    [
        "Sou cadeirante e quero ir a um museu",
        "Estou de cadeira de rodas",
        "Minha mãe tem mobilidade reduzida",
        "Preciso de lugares acessíveis",
        "Só lugares com rampa, por favor",
        "Tenho deficiência física",
    ],
)
def test_detects_accessibility_need(text):
    assert text_requires_accessibility(text)


@pytest.mark.parametrize(
    "text",
    [
        None,
        "Quero um passeio cultural tranquilo",
        "Algo com preço acessível",
        "Não precisa ser acessível",
        "Valores acessíveis, por favor",
    ],
)
def test_ignores_text_without_accessibility_need(text):
    assert not text_requires_accessibility(text)


@pytest.mark.parametrize(
    ("text", "cap"),
    [
        ("Quero gastar até R$ 50", 50.0),
        ("tenho r$30,50 pra hoje", 30.5),
        ("no máximo 40 reais", 40.0),
        ("entre 20 e 60 reais", 60.0),
        ("posso gastar R$ 1.200", 1200.0),
        ("Quero um passeio sem gastar nada", 0.0),
        ("não quero gastar dinheiro hoje", 0.0),
        ("só coisas gratuitas", 0.0),
    ],
)
def test_extracts_budget_cap(text, cap):
    assert text_budget_cap(text) == cap


@pytest.mark.parametrize(
    "text",
    [None, "Quero um museu e um café", "sem gastar muito", "um passeio de 2 horas", "museu gratuito"],
)
def test_no_budget_cap_without_clear_amount(text):
    assert text_budget_cap(text) is None


def test_text_only_tightens_filters():
    looser = make_request(budget=20, accessible=True, text="Posso gastar até 80 reais")
    result, notes = apply_text_constraints(looser)
    assert result.budget == 20
    assert result.accessible is True
    assert notes == []

    tighter = make_request(budget=100, text="sou cadeirante e tenho R$ 25")
    result, notes = apply_text_constraints(tighter)
    assert result.budget == 25
    assert result.accessible is True
    assert len(notes) == 2


def test_api_applies_accessibility_from_text():
    response = client.post(
        "/itineraries", json=request_payload(text="Sou cadeirante, quero conhecer a cidade")
    )

    assert response.status_code == 200
    body = response.json()
    assert body["notes"][0].startswith("Pelo seu pedido")
    for stop in body["stops"]:
        assert is_accessible(Place.model_validate(stop["place"]))


def test_api_applies_free_budget_from_text():
    response = client.post(
        "/itineraries", json=request_payload(text="Quero passear sem gastar nada")
    )

    assert response.status_code == 200
    for stop in response.json()["stops"]:
        assert known_cost(Place.model_validate(stop["place"])) == 0


def test_replace_respects_constraints_from_original_text():
    original = request_payload(text="Sou cadeirante", preferences=["museu"])
    current = place_payload("current-1", "Museu atual")
    blocked = place_payload("sem-rampa", "Museu sem rampa")
    blocked["acessibilidade"] = {"selo": "nao_informada", "tem_rampa": "nao", "outros_itens": []}
    allowed = place_payload("com-rampa", "Museu com rampa")

    response = client.post(
        "/itineraries/stops/replace",
        json={
            "original_request": original,
            "current_stops": [stop_payload(current)],
            "candidates": [blocked, allowed],
            "stop_index": 0,
        },
    )

    assert response.status_code == 200
    assert response.json()["stops"][0]["place"]["id_origem"] == "com-rampa"
