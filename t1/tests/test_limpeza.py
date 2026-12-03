import pytest

from t1.notebooks.limpeza import (
    accessibility,
    canonical_category,
    canonical_cost,
    canonical_env,
    category_duration,
    clean_text,
    horario,
    validate,
)


@pytest.mark.parametrize(
    ("value", "expected"),
    [
        ("aberto", "aberto"),
        ("outdoor", "aberto"),
        ("fechado", "fechado"),
        ("indoor", "fechado"),
        ("misto", "misto"),
    ],
)
def test_canonical_environment(value, expected):
    assert canonical_env(value, {}) == expected


def test_environment_is_not_inferred_without_evidence():
    assert canonical_env(None, {}) is None


@pytest.mark.parametrize(
    ("category", "expected"),
    [
        ("parque", "aberto"),
        ("museu", "fechado"),
        ("restaurante", "misto"),
        ("bar", "misto"),
        ("cafeteria", "misto"),
    ],
)
def test_known_category_environment_table(category, expected):
    assert canonical_env(None, {}, category) == expected


def test_canonical_cost_and_value():
    assert canonical_cost("free", None) == ("gratis", 0.0)
    assert canonical_cost("paid", "25") == ("pago", 25.0)
    assert canonical_cost(None, None) == ("nao_informado", None)


def test_accessibility_and_ramp():
    result = accessibility(
        {"acessibilidade": "Sim", "acessibilidade_fisica": ["Elevador", "Corrimão e rampa"]},
        {},
    )
    assert result == {
        "selo": "confirmada",
        "tem_rampa": "sim",
        "outros_itens": [],
    }


def test_category_duration_reference():
    assert canonical_category({"area": ["Museu (Patrimônio Material)", "Teatro"]}) == "museu"
    assert category_duration("museu") == (120, "museu")
    assert category_duration("categoria desconhecida") == (60, "padrao")


def test_clean_text():
    assert clean_text("<p>  Texto&nbsp;<b>limpo</b>  </p>") == "Texto limpo"


def test_horario_contract_shape():
    assert horario({"horario": "Segunda a sexta"}, {}) == {
        "status": "texto_livre",
        "texto_original": "Segunda a sexta",
        "dias": None,
    }


def test_validate_rejects_missing_environment():
    row = {
        "fonte": "mapa_cultura",
        "id_origem": "1",
        "tipo": "local_fixo",
        "nome": "Lugar",
        "categoria": "museu",
        "endereco": "",
        "latitude": -30,
        "longitude": -51,
        "ativo": True,
        "ambiente": None,
        "custo_tipo": "nao_informado",
        "duracao_media_min": 120,
        "horario_funcionamento": {"status": "nao_informado", "dias": None},
        "acessibilidade": {
            "selo": "nao_informada",
            "tem_rampa": "nao_informado",
            "outros_itens": [],
        },
        "tags_extras": [],
    }
    assert any("ambiente" in error for error in validate(row))
