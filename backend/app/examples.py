"""Exemplos exibidos no Swagger (/docs). A troca de parada envia os lugares no próprio pedido."""

MARGS = {
    "id_origem": "mc_espaco_1045",
    "fonte": "mapa_cultura",
    "tipo": "local_fixo",
    "nome": "Museu de Arte do Rio Grande do Sul (MARGS)",
    "categoria": "museu",
    "endereco": "Praça da Alfândega, s/n - Centro Histórico, Porto Alegre",
    "latitude": -30.0294,
    "longitude": -51.2312,
    "ativo": True,
    "atualizado_em": "2026-11-20T03:00:00-03:00",
    "ambiente": "fechado",
    "custo_tipo": "gratis",
    "valor_estimado": 0.0,
    "duracao_media_min": 90,
    "agenda_evento": None,
    "horario_funcionamento": {
        "status": "estruturado",
        "dias": {
            "seg": None,
            "ter": "10:00-19:00",
            "qua": "10:00-19:00",
            "qui": "10:00-19:00",
            "sex": "10:00-19:00",
            "sab": "10:00-19:00",
            "dom": "10:00-19:00",
        },
        "texto_original": "Terça a domingo, das 10h às 19h.",
    },
    "acessibilidade": {
        "selo": "confirmada",
        "tem_rampa": "sim",
        "outros_itens": ["elevador", "banheiro_adaptado"],
    },
    "descricao": "Museu público de artes visuais com exposições permanentes e temporárias.",
    "link_origem": "https://www.margs.rs.gov.br",
    "tags_extras": ["arte", "historico", "centro"],
}

BASIC_REQUEST = {
    "location": {"latitude": -30.0346, "longitude": -51.2177},
    "date": "2026-11-28",
    "text": "Quero ver arte e tomar um café",
    "budget": 80.0,
    "max_stops": 4,
}

CREATE_EXAMPLES = {
    "texto_livre": {
        "summary": "Pedido por texto",
        "description": "Só o texto do usuário; as preferências são extraídas dele.",
        "value": BASIC_REQUEST,
    },
    "acessivel_a_pe": {
        "summary": "Acessível, a pé, com feedback",
        "description": "Exige acessibilidade, estima o deslocamento a pé e usa feedback local.",
        "value": {
            "location": {"latitude": -30.0346, "longitude": -51.2177},
            "date": "2026-11-28",
            "preferences": ["museu", "parque", "cafeteria"],
            "budget": 100.0,
            "accessible": True,
            "max_stops": 5,
            "text": "Um passeio tranquilo pelo centro",
            "feedback_rejeitados": ["osm_node_ex_16"],
            "feedback_aprovados": ["osm_node_ex_13"],
            "transport": "a_pe",
        },
    },
}

REPLACE_EXAMPLES = {
    "trocar_primeira": {
        "summary": "Trocar a 1ª parada",
        "description": "Sem `candidates`: o backend busca substitutas na fonte de dados.",
        "value": {
            "original_request": BASIC_REQUEST,
            "current_stops": [
                {
                    "place": MARGS,
                    "same_venue": [],
                    "justification": "Combina com o que você pediu.",
                    "estimated_cost": 0.0,
                    "visit_minutes": 90,
                    "travel_minutes": None,
                    "distance_from_previous_km": 1.67,
                }
            ],
            "candidates": [],
            "stop_index": 0,
            "reason": "Já visitei este museu",
        },
    },
}
