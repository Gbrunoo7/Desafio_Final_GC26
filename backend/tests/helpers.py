from app.schemas import ItineraryRequest, Place


def place_payload(place_id: str, name: str, category: str = "museu") -> dict:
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
        "acessibilidade": {"selo": "confirmada", "tem_rampa": "sim", "outros_itens": []},
        "valor_estimado": 0,
        "tags_extras": [category],
    }


def stop_payload(place: dict) -> dict:
    return {"place": place}


def make_place(place_id: str = "p1", **overrides) -> Place:
    data = place_payload(place_id, f"Lugar {place_id}")
    data.update(overrides)
    return Place.model_validate(data)


def request_payload(**overrides) -> dict:
    data = {
        "location": {"latitude": -30.0346, "longitude": -51.2177},
        "date": "2026-11-28",  # sábado
        "preferences": [],
        "budget": 100,
        "accessible": False,
        "max_stops": 5,
    }
    data.update(overrides)
    return data


def make_request(**overrides) -> ItineraryRequest:
    return ItineraryRequest.model_validate(request_payload(**overrides))
