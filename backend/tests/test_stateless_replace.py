from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def place_payload(place_id: str, name: str, category: str = "museu"):
    return {
        "id_origem": place_id,
        "fonte": "mapa_cultura",
        "tipo": "local_fixo",
        "nome": name,
        "categoria": category,
        "endereco": "Centro, Porto Alegre",
        "latitude": -30.0294,
        "longitude": -51.2312,
        "ativo": True,
        "atualizado_em": "2026-11-20T03:00:00-03:00",
        "ambiente": "fechado",
        "custo_tipo": "gratis",
        "duracao_media_min": 60,
        "agenda_evento": None,
        "horario_funcionamento": {"status": "estruturado", "dias": {}},
        "acessibilidade": {
            "selo": "confirmada",
            "tem_rampa": "sim",
            "outros_itens": [],
        },
        "valor_estimado": 0,
        "tags_extras": [category],
    }


def replacement_payload():
    return {
        "original_request": {
            "location": {"latitude": -30.0346, "longitude": -51.2177},
            "date": "2026-11-21",
            "preferences": ["museu"],
            "budget": 100,
            "accessible": True,
            "max_stops": 5,
        },
        "current_stops": [place_payload("current-1", "Museu atual")],
        "candidates": [place_payload("replacement-1", "Museu substituto")],
        "stop_index": 0,
        "reason": "Não quero visitar este local",
    }


def test_stateless_replace_does_not_require_saved_itinerary():
    response = client.post("/itineraries/stops/replace", json=replacement_payload())

    assert response.status_code == 200
    body = response.json()
    assert body["replaced_index"] == 0
    assert body["stops"][0]["id_origem"] == "replacement-1"


def test_replace_rejects_index_outside_current_stops():
    payload = replacement_payload()
    payload["stop_index"] = 1

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.status_code == 422


def test_replace_returns_controlled_404_without_eligible_candidate():
    payload = replacement_payload()
    payload["candidates"] = []

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.status_code == 404
    assert "elegível" in response.json()["detail"]


def test_create_itinerary_accepts_contract_payload():
    response = client.post(
        "/itineraries",
        json={
            "location": {"latitude": -30.0346, "longitude": -51.2177},
            "date": "2026-11-21",
            "preferences": ["museu"],
            "budget": 100,
            "accessible": True,
            "max_stops": 5,
        },
    )

    assert response.status_code == 200
    assert response.json()["itinerary_id"]


def test_replace_preserves_other_stops():
    payload = replacement_payload()
    payload["current_stops"].append(place_payload("keep-2", "Museu preservado", "parque"))
    payload["current_stops"].append(place_payload("keep-3", "Terceira parada", "cafe"))

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.status_code == 200
    stops = response.json()["stops"]
    assert [stop["id_origem"] for stop in stops] == [
        "replacement-1",
        "keep-2",
        "keep-3",
    ]


def test_replace_skips_unconfirmed_accessibility_when_required():
    payload = replacement_payload()
    unknown = place_payload("unknown-1", "Museu sem informação")
    unknown["acessibilidade"]["selo"] = "nao_informada"
    payload["candidates"] = [unknown, place_payload("replacement-1", "Museu acessível")]

    response = client.post("/itineraries/stops/replace", json=payload)

    assert response.status_code == 200
    assert response.json()["stops"][0]["id_origem"] == "replacement-1"
