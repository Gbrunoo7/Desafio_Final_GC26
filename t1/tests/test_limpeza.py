import pytest

from t1.notebooks.limpeza import (
    accessibility,
    canonical_category,
    canonical_cost,
    canonical_env,
    category_duration,
    clean_text,
    horario,
    normalize_collection,
    normalize_one,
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


def test_environment_is_not_guessed_from_venue_category():
    assert canonical_env(None, {}) is None


@pytest.mark.parametrize(
    ("tags", "expected"),
    [
        ({"indoor": "yes"}, "fechado"),
        ({"indoor": "no"}, "aberto"),
        ({"indoor": "both"}, "misto"),
        ({"leisure": "park"}, "aberto"),
    ],
)
def test_environment_uses_explicit_source_tags(tags, expected):
    assert canonical_env(None, tags) == expected


def test_canonical_cost_and_value():
    assert canonical_cost("free", None) == ("gratis", 0.0)
    assert canonical_cost("Gratuito", None) == ("gratis", 0.0)
    assert canonical_cost("paid", "25") == ("pago", 25.0)
    assert canonical_cost(None, "R$ 1.234,50") == ("pago", 1234.5)
    assert canonical_cost(None, None) == ("nao_informado", None)


def test_accessibility_and_ramp():
    result = accessibility(
        {"acessibilidade": "Sim", "acessibilidade_fisica": ["Elevador", "Corrimão e rampa"]},
        {},
    )
    assert result == {
        "selo": "confirmada",
        "tem_rampa": "sim",
        "outros_itens": ["Elevador", "Corrimão e rampa"],
    }


def test_accessibility_reads_osm_wheelchair_ramp_tag_and_preserves_negative():
    result = accessibility({"wheelchair": "no"}, {"ramp:wheelchair": "yes"})
    assert result == {
        "selo": "nao_informada",
        "tem_rampa": "sim",
        "outros_itens": ["wheelchair=no"],
    }


def test_category_duration_reference():
    assert canonical_category({"area": ["Museu (Patrimônio Material)", "Teatro"]}) == "museu"
    assert category_duration("museu") == (120, "museu")
    assert category_duration("categoria desconhecida") == (60, "padrao")


@pytest.mark.parametrize(
    ("raw", "category", "duration"),
    [
        ("park", "parque", 90),
        ("restaurant", "restaurante", 75),
        ("fast_food", "restaurante", 75),
        ("food_court", "restaurante", 75),
        ("bbq", "restaurante", 75),
        ("cafe", "cafeteria", 45),
        ("ice_cream", "cafeteria", 45),
        ("pub", "bar", 90),
        ("nature_reserve", "parque", 90),
    ],
)
def test_osm_categories_are_canonicalized(raw, category, duration):
    assert canonical_category(raw) == category
    assert category_duration(category) == (duration, next(
        token for token in ("parque", "restaurante", "cafeteria", "bar") if token in category
    ))


@pytest.mark.parametrize(
    ("amenity", "category"),
    [("ice_cream", "cafeteria"), ("bbq", "restaurante"), ("marketplace", "feira")],
)
def test_new_overpass_amenities_are_normalized_for_t1(amenity, category):
    row = normalize_one(
        {
            "type": "node",
            "id": 123,
            "lat": -30.03,
            "lon": -51.22,
            "tags": {"name": "Local de teste", "amenity": amenity},
        },
        "osm",
    )

    assert row is not None
    assert row["categoria"] == category


@pytest.mark.parametrize("category", ["arts_centre", "community_centre"])
def test_osm_cultural_centres_map_to_canonical_category(category):
    assert canonical_category(category) == "centro cultural"
    assert category_duration("centro cultural") == (90, "centro cultural")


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


def test_validate_rejects_blank_identifier_and_invalid_event_schedule():
    row = {
        "fonte": "mapa_cultura",
        "id_origem": "",
        "tipo": "evento",
        "nome": "Evento",
        "categoria": "evento",
        "endereco": "Rua",
        "latitude": -30,
        "longitude": -51,
        "ativo": True,
        "atualizado_em": "2026-12-01T10:00:00+00:00",
        "ambiente": "fechado",
        "custo_tipo": "nao_informado",
        "duracao_media_min": 60,
        "agenda_evento": {"inicio": "data-inválida"},
        "horario_funcionamento": {"status": "nao_informado", "dias": None},
        "acessibilidade": {
            "selo": "nao_informada",
            "tem_rampa": "nao_informado",
            "outros_itens": [],
        },
        "tags_extras": [],
    }
    errors = validate(row)
    assert any("id_origem" in error for error in errors)
    assert any("ISO 8601" in error for error in errors)


def test_normalize_osm_place_and_preserve_useful_tags():
    row = normalize_one(
        {
            "type": "node",
            "id": 123,
            "lat": -30.03,
            "lon": -51.22,
            "tags": {
                "name": "Praça",
                "leisure": "park",
                "ramp:wheelchair": "yes",
                "opening_hours": "24/7",
                "addr:street": "Rua A",
                "cuisine": "regional",
            },
        },
        "osm",
    )
    assert row is not None
    assert row["categoria"] == "parque"
    assert row["ambiente"] == "aberto"
    assert row["endereco"] == "Rua A"
    assert row["acessibilidade"]["tem_rampa"] == "sim"
    assert "cuisine=regional" in row["tags_extras"]
    assert row["horario_funcionamento"]["status"] == "texto_livre"


def test_mapa_address_uses_structured_source_fields_when_address_is_missing():
    row = normalize_one(
        {
            "id": 456,
            "name": "Centro Cultural",
            "location": {"latitude": -30.03, "longitude": -51.22},
            "En_Nome_Logradouro": "Rua A",
            "En_Num": "123",
            "En_Bairro": "Centro",
            "En_Municipio": "Porto Alegre",
            "En_Estado": "RS",
            "En_CEP": "90000-000",
            "ambiente": "fechado",
        },
        "mapa",
    )
    assert row is not None
    assert row["endereco"] == "Rua A, 123, Centro, Porto Alegre, RS, 90000-000"


def test_normalize_collection_includes_deduplicated_event_occurrences():
    mapa = {
        "metadata": {"coletado_em": "2026-12-01T10:00:00+00:00"},
        "spaces": [
            {
                "id": 1,
                "name": "Centro Cultural",
                "location": {"latitude": "-30.03", "longitude": "-51.22"},
                "endereco": "Rua A",
                "ambiente": "fechado",
                "acessibilidade": "Sim",
                "horario": "Segunda a sexta",
                "terms": {"area": ["Teatro"]},
            }
        ],
        "events": [{"id": 2, "name": "Peça", "shortDescription": "Peça teatral"}],
        "event_occurrences": [
            {
                "id": 3,
                "eventId": 2,
                "spaceId": 1,
                "startsAt": "2026-12-10T18:00:00-03:00",
                "endsAt": "2026-12-10T20:30:00-03:00",
                "price": "R$ 25,00",
            },
            {
                "id": 4,
                "eventId": 2,
                "spaceId": 1,
                "startsAt": "2026-12-10T18:00:00-03:00",
                "endsAt": "2026-12-10T20:30:00-03:00",
                "price": "R$ 25,00",
            },
        ],
    }
    valid, rejected, stats = normalize_collection(mapa)
    assert not rejected
    assert all(not validate(row) for row in valid)
    assert [row["tipo"] for row in valid] == ["local_fixo", "evento"]
    event = next(row for row in valid if row["tipo"] == "evento")
    assert event["agenda_evento"]["inicio"] == "2026-12-10T18:00:00-03:00"
    assert event["duracao_media_min"] == 150
    assert event["custo_tipo"] == "pago"
    assert event["valor_estimado"] == 25.0
    assert stats["duplicados_removidos"] == 1


def test_normalize_collection_deduplicates_missing_ids_by_name_and_coordinates():
    place = {
        "name": "Espaço sem identificador",
        "location": {"latitude": -30.03, "longitude": -51.22},
        "endereco": "Rua A",
        "ambiente": "fechado",
    }
    valid, rejected, stats = normalize_collection({
        "metadata": {"coletado_em": "2026-12-01T10:00:00+00:00"},
        "spaces": [
            dict(place),
            dict(place),
            {
                **place,
                "location": {"latitude": -30.04, "longitude": -51.22},
            },
        ],
    })

    assert not valid
    assert len(rejected) == 2
    assert stats["duplicados_removidos"] == 1
    assert all(any("id_origem" in error for error in row["_erros_validacao"]) for row in rejected)


def test_environment_without_evidence_uses_category_rule_and_is_tagged():
    row = normalize_one(
        {
            "id": 7,
            "name": "Teatro X",
            "location": {"latitude": -30.03, "longitude": -51.22},
            "endereco": "Rua A",
            "type": {"id": 2009, "name": "Teatro"},
        },
        "mapa",
    )
    assert row["categoria"] == "teatro"
    assert row["ambiente"] == "fechado"
    assert "ambiente_inferido=categoria" in row["tags_extras"]
    assert not validate({**row, "atualizado_em": "2026-12-01T10:00:00+00:00"})


def test_mapa_category_falls_back_to_area_and_then_to_cultural_space():
    base = {"id": 8, "name": "Espaço", "location": {"latitude": -30.03, "longitude": -51.22}}
    with_area = normalize_one({**base, "type": {"id": 2040, "name": "Outros (informar qual)"},
                               "terms": {"area": ["Cinema"], "tag": ["#portoalegre"]}}, "mapa")
    without = normalize_one({**base, "terms": {"area": ["Produção Cultural"]}}, "mapa")
    assert with_area["categoria"] == "cinema"
    assert without["categoria"] == "espaco cultural"
    assert without["ambiente"] == "misto"


def test_osm_from_nominatim_uses_display_name_and_known_tag():
    row = normalize_one(
        {
            "type": "relation",
            "id": 1,
            "lat": -30.02,
            "lon": -51.20,
            "tags": {"name": "Parque Moinhos de Vento", "tourism": "attraction", "leisure": "park"},
            "display_name": "Parque Moinhos de Vento, Porto Alegre, RS",
        },
        "osm",
    )
    assert row["categoria"] == "parque"
    assert row["endereco"] == "Parque Moinhos de Vento, Porto Alegre, RS"
    assert row["custo_tipo"] == "gratis"
    assert row["valor_estimado"] == 0.0
    assert "custo_inferido=espaco_publico" in row["tags_extras"]


def test_park_with_explicit_fee_is_not_marked_free():
    row = normalize_one(
        {"type": "node", "id": 2, "lat": -30.02, "lon": -51.20,
         "tags": {"name": "Parque pago", "leisure": "park", "fee": "yes", "addr:street": "Rua A"}},
        "osm",
    )
    assert row["custo_tipo"] == "pago"
    assert "custo_inferido=espaco_publico" not in row["tags_extras"]


def test_places_outside_collected_city_go_to_review():
    def space(ident, lat, lon):
        return {"id": ident, "name": f"Espaço {ident}", "endereco": "Rua A",
                "location": {"latitude": lat, "longitude": lon}}

    valid, rejected, _ = normalize_collection({
        "metadata": {"coletado_em": "2026-12-01T10:00:00+00:00", "cidade": "Porto Alegre"},
        "spaces": [space(1, -30.03, -51.22), space(2, 0.0, 0.0), space(3, -30.22, -50.36)],
    })
    assert [row["id_origem"] for row in valid] == ["1"]
    assert all("coordenadas fora da cidade coletada" in row["_erros_validacao"] for row in rejected)


def test_osm_area_uses_center_coordinates():
    row = normalize_one(
        {
            "type": "way",
            "id": 34414157,
            "center": {"lat": -30.0517188, "lon": -51.1763901},
            "tags": {"name": "Jardim Botânico", "leisure": "garden", "addr:street": "Rua Salvador França"},
        },
        "osm",
    )
    assert row is not None
    assert (row["latitude"], row["longitude"]) == (-30.0517188, -51.1763901)
    assert row["id_origem"] == "way/34414157"
    assert row["categoria"] == "parque"


def test_missing_address_is_flagged_instead_of_rejected():
    row = normalize_one(
        {"type": "way", "id": 5, "center": {"lat": -30.03, "lon": -51.21},
         "tags": {"name": "Praça Sem Rua", "leisure": "park"}},
        "osm",
    )
    assert row["endereco"] == "Endereço não informado"
    assert "endereco=nao_informado_na_fonte" in row["tags_extras"]
    assert not validate({**row, "atualizado_em": "2026-12-01T10:00:00+00:00"})


def test_contatos_do_osm_ficam_fora_da_base():
    from t1.notebooks.limpeza import is_contact_tag

    for key in ("email", "contact:email", "phone", "contact:phone", "contact:whatsapp", "fax"):
        assert is_contact_tag(key)
    for key in ("cuisine", "outdoor_seating", "contact:instagram", "internet_access"):
        assert not is_contact_tag(key)


def test_osm_marketplace_is_a_free_fair():
    row = normalize_one(
        {"type": "node", "id": 9, "lat": -30.03, "lon": -51.21,
         "tags": {"name": "Brique da Redenção", "amenity": "marketplace"}},
        "osm",
    )

    assert row["categoria"] == "feira"
    assert row["custo_tipo"] == "gratis"
    assert row["duracao_media_min"] == 60


def test_mapa_art_and_craft_market_type_is_a_fair():
    assert canonical_category("Mercados de arte e artesanato") == "feira"
