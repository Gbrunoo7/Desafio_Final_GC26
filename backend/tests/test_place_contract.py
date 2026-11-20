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
