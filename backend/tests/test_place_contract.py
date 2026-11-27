import pytest
from pydantic import ValidationError

from app.schemas import Accessibility, Place, Schedule


def test_place_contract_accepts_example_fields():
    place = Place(
        id_origem="mc_espaco_1045",
        fonte="mapa_cultura",
        tipo="local_fixo",
        nome="MARGS",
        categoria="museu",
        endereco="Centro Histórico, Porto Alegre",
        latitude=-30.0294,
        longitude=-51.2312,
        ativo=True,
        atualizado_em="2026-11-20T03:00:00-03:00",
        ambiente="fechado",
        custo_tipo="gratis",
        valor_estimado=0,
        duracao_media_min=90,
        agenda_evento=None,
        horario_funcionamento=Schedule(status="estruturado", dias={}, texto_original=None),
        acessibilidade=Accessibility(
            selo="confirmada",
            tem_rampa="sim",
            outros_itens=["elevador"],
        ),
        descricao="Museu",
        link_origem="https://www.margs.rs.gov.br",
        tags_extras=["arte"],
    )

    assert place.id_origem == "mc_espaco_1045"
    assert place.acessibilidade.tem_rampa.value == "sim"


def test_event_requires_agenda():
    event_data = {
        "id_origem": "mc_evento_200",
        "fonte": "mapa_cultura",
        "tipo": "evento",
        "nome": "Exposição temporária",
        "categoria": "exposicao",
        "endereco": "Centro, Porto Alegre",
        "latitude": -30.0294,
        "longitude": -51.2312,
        "ativo": True,
        "atualizado_em": "2026-11-20T03:00:00-03:00",
        "ambiente": "fechado",
        "custo_tipo": "pago",
        "valor_estimado": 20,
        "duracao_media_min": 60,
        "agenda_evento": None,
        "horario_funcionamento": {"status": "nao_informado"},
        "acessibilidade": {
            "selo": "confirmada",
            "tem_rampa": "sim",
            "outros_itens": [],
        },
    }

    with pytest.raises(ValidationError, match="agenda_evento"):
        Place.model_validate(event_data)
