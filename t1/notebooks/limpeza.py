"""T1 - Normalização para o contrato Supabase public.lugares."""
from __future__ import annotations

import argparse
import json
import re
import unicodedata
from datetime import datetime
from html.parser import HTMLParser
from pathlib import Path
from typing import Any

DURACAO_POR_CATEGORIA = {
    "parque": 90, "praca": 45, "museu": 120, "galeria": 60,
    "centro cultural": 90, "teatro": 150, "cinema": 150,
    "biblioteca": 60, "restaurante": 75, "cafeteria": 45, "bar": 90,
    "espaco cultural": 60, "feira": 60,
}
DURACAO_PADRAO_MIN = 60
# Regra padrão do MVP: sem evidência na fonte, o ambiente vem da categoria. O registro
# recebe a tag "ambiente_inferido=categoria" para distinguir dado da fonte de regra.
AMBIENTE_POR_CATEGORIA = {
    "parque": "aberto", "praca": "aberto",
    "museu": "fechado", "galeria": "fechado", "centro cultural": "fechado",
    "teatro": "fechado", "cinema": "fechado", "biblioteca": "fechado",
    "restaurante": "fechado", "cafeteria": "fechado", "bar": "fechado",
}
AMBIENTE_PADRAO = "misto"
# Parques, praças e feiras públicos não cobram entrada; marcado com "custo_inferido=espaco_publico".
CATEGORIAS_GRATUITAS = {"parque", "praca", "feira"}
# Recorte de Porto Alegre usado pelo T2 (sul, oeste, norte, leste), com folga de ~2 km.
PORTO_ALEGRE_BBOX = (-30.2576, -51.3000, -29.9050, -51.0100)
BBOX_FOLGA = 0.02
# Áreas verdes do OSM quase nunca têm rua e número. O mapa e a navegação usam as coordenadas;
# o texto só avisa a falta (tag "endereco=nao_informado_na_fonte").
ENDERECO_NAO_INFORMADO = "Endereço não informado"
AMBIENTES = {"aberto", "fechado", "misto"}
CUSTOS = {"gratis", "pago", "nao_informado"}
SELLOS = {"confirmada", "parcial", "nao_informada"}
RAMPAS = {"sim", "nao", "nao_informado"}

class _TextParser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts: list[str] = []
    def handle_data(self, data: str) -> None:
        self.parts.append(data)

def clean_text(value: Any) -> Any:
    if not isinstance(value, str):
        return value
    parser = _TextParser()
    parser.feed(value)
    text = " ".join(parser.parts) if "<" in value and ">" in value else value
    return re.sub(r"\s+", " ", text).strip()

def norm(value: Any) -> str:
    text = unicodedata.normalize("NFKD", str(value or "").casefold())
    return " ".join("".join(c for c in text if not unicodedata.combining(c)).split())

def first(record: dict, *keys: str, default=None):
    for key in keys:
        value = record.get(key)
        if value is not None and not (isinstance(value, str) and not value.strip()):
            return value
    return default

def number(value):
    if isinstance(value, bool):
        return None
    try:
        n = float(value)
        return n if n == n and n not in (float("inf"), float("-inf")) else None
    except (TypeError, ValueError):
        return None

def price_amount(value: Any) -> float | None:
    amount = number(value)
    if amount is not None:
        return amount
    if not isinstance(value, str):
        return None
    text = value.strip().replace("\xa0", " ").casefold()
    text = re.sub(r"^r\$\s*", "", text)
    if re.fullmatch(r"\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?", text):
        text = text.replace(".", "").replace(",", ".")
    elif re.fullmatch(r"\d+(?:,\d{1,2})?", text):
        text = text.replace(",", ".")
    elif not re.fullmatch(r"\d+(?:\.\d{1,2})?", text):
        return None
    return number(text)

def coords(record: dict, source: str):
    if source == "osm":
        geometry = record.get("geometry") or {}
        xy = geometry.get("coordinates") if isinstance(geometry, dict) else None
        if isinstance(xy, (list, tuple)) and len(xy) >= 2:
            return number(xy[1]), number(xy[0])
        # Áreas (way/relation) vêm do Overpass com "out center": coordenadas em record["center"].
        center = record.get("center") if isinstance(record.get("center"), dict) else {}
        return (number(first(record, "lat", default=center.get("lat"))),
                number(first(record, "lon", default=center.get("lon"))))
    location = record.get("location") or {}
    return number(first(location, "latitude", default=record.get("latitude"))), number(first(location, "longitude", default=record.get("longitude")))

def valid_coords(lat, lon):
    return lat is not None and lon is not None and -90 <= lat <= 90 and -180 <= lon <= 180

def canonical_env(value: Any, tags: dict) -> str | None:
    text = norm(value)
    mapping = {"aberto": "aberto", "open": "aberto", "outdoor": "aberto",
               "fechado": "fechado", "indoor": "fechado", "closed": "fechado",
               "misto": "misto", "mixed": "misto", "both": "misto"}
    if text in mapping:
        return mapping[text]
    indoor = norm(tags.get("indoor"))
    if indoor in {"both", "mixed"}:
        return "misto"
    if indoor in {"yes", "room", "corridor", "area", "indoor"}:
        return "fechado"
    if indoor in {"no", "outdoor"}:
        return "aberto"
    if norm(tags.get("leisure")) in {"park", "garden", "playground", "nature_reserve"}:
        return "aberto"
    return None

def inferred_env(category: str) -> str:
    return AMBIENTE_POR_CATEGORIA.get(category, AMBIENTE_PADRAO)

def inside_bbox(lat: float, lon: float, bbox: tuple[float, float, float, float]) -> bool:
    south, west, north, east = bbox
    return (south - BBOX_FOLGA <= lat <= north + BBOX_FOLGA
            and west - BBOX_FOLGA <= lon <= east + BBOX_FOLGA)

def canonical_cost(value: Any, price: Any) -> tuple[str, float | None]:
    text = norm(value)
    price_text = norm(price)
    amount = price_amount(price)
    if text in {"free", "gratis", "gratuito", "gratuita", "no", "nao", "0"} or price_text in {
        "free", "gratis", "gratuito", "gratuita", "no", "nao", "0"
    } or amount == 0:
        return "gratis", 0.0
    if text in {"yes", "paid", "pago", "paga", "sim"} or (amount is not None and amount > 0):
        return "pago", amount
    return "nao_informado", None

def accessibility(record: dict, tags: dict) -> dict:
    raw = norm(first(record, "acessibilidade", "wheelchair", default=""))
    wheelchair = norm(first(record, "wheelchair", default=tags.get("wheelchair", "")))
    ramp_raw = norm(first(
        record,
        "tem_rampa",
        "ramp:wheelchair",
        "ramp",
        default=tags.get("ramp:wheelchair", tags.get("ramp", "")),
    ))
    accessibility_items = record.get("acessibilidade_fisica")
    extra_items: list[str] = []
    if isinstance(accessibility_items, list):
        for item in accessibility_items:
            cleaned = clean_text(item)
            if not isinstance(cleaned, str) or not cleaned:
                continue
            item_text = norm(cleaned)
            if "rampa" in item_text:
                ramp_raw = "nao" if re.search(r"\b(sem|nao|não)\b", item_text) else "sim"
            extra_items.append(cleaned)
    yes = {"yes", "sim", "true", "1"}
    no = {"no", "nao", "false", "0"}
    ramp = "sim" if ramp_raw in yes else "nao" if ramp_raw in no else "nao_informado"
    if raw in yes or wheelchair in yes:
        seal = "confirmada"
    elif raw in {"partial", "parcial", "limited", "limitada"} or wheelchair in {"limited", "partial"}:
        seal = "parcial"
    else:
        seal = "nao_informada"
    if wheelchair in no:
        extra_items.append(f"wheelchair={wheelchair}")
    if raw in no and wheelchair not in no:
        extra_items.append(f"acessibilidade_fonte={raw}")
    return {
        "selo": seal,
        "tem_rampa": ramp,
        "outros_itens": list(dict.fromkeys(extra_items)),
    }

def horario(record: dict, tags: dict) -> dict:
    raw = first(record, "horario", "horario_funcionamento", "opening_hours", default=tags.get("opening_hours"))
    if isinstance(raw, dict):
        if raw.get("status") in {"estruturado", "texto_livre", "nao_informado"}:
            result = dict(raw)
            result.setdefault("dias", None)
            return result
        return {"status": "nao_informado", "dias": None}
    if isinstance(raw, str) and raw.strip():
        return {"status": "texto_livre", "texto_original": clean_text(raw), "dias": None}
    return {"status": "nao_informado", "dias": None}

def category_duration(category: str) -> tuple[int, str]:
    key = norm(category)
    for token, minutes in DURACAO_POR_CATEGORIA.items():
        if token in key:
            return minutes, token
    return DURACAO_PADRAO_MIN, "padrao"

# E-mail e telefone de estabelecimentos: públicos no OSM, mas nenhum consumidor usa e o
# repositório é público. Ficam fora da base limpa.
CONTACT_TAG_KEYS = {"email", "phone", "mobile", "fax"}


def is_contact_tag(key: str) -> bool:
    base = key.split(":", 1)[1] if key.startswith("contact:") else key
    return base in CONTACT_TAG_KEYS or base == "whatsapp"


def canonical_category(raw_category: Any) -> str:
    if isinstance(raw_category, dict):
        values = []
        for value in raw_category.values():
            if isinstance(value, list):
                values.extend(str(item) for item in value)
            elif value not in (None, ""):
                values.append(str(value))
        raw_category = " ".join(values)
    text = clean_text(raw_category) or "nao_classificado"
    normalized = norm(text).replace("_", " ")
    mappings = (
        # Antes de "park": "marketplace" não contém, mas "mercados de arte" vem do Mapa da Cultura.
        ("marketplace", "feira"), ("mercados de arte e artesanato", "feira"), ("feira", "feira"),
        ("museum", "museu"), ("museu", "museu"),
        ("gallery", "galeria"), ("galeria", "galeria"),
        ("cultural center", "centro cultural"), ("centro cultural", "centro cultural"),
        ("arts centre", "centro cultural"), ("arts center", "centro cultural"),
        ("community centre", "centro cultural"), ("community center", "centro cultural"),
        ("theatre", "teatro"), ("theater", "teatro"), ("teatro", "teatro"),
        ("cinema", "cinema"),
        ("library", "biblioteca"), ("biblioteca", "biblioteca"),
        ("park", "parque"), ("garden", "parque"), ("playground", "parque"),
        ("nature reserve", "parque"), ("parque", "parque"), ("praca", "praca"),
        ("restaurant", "restaurante"), ("bbq", "restaurante"), ("fast food", "restaurante"),
        ("food court", "restaurante"), ("restaurante", "restaurante"),
        ("pontos e pontoes de cultura", "centro cultural"), ("ponto de cultura", "centro cultural"),
        ("espaco multiuso", "centro cultural"),
        ("coffee shop", "cafeteria"), ("ice cream", "cafeteria"), ("cafe", "cafeteria"),
        ("cafeteria", "cafeteria"), ("pub", "bar"), ("bar", "bar"),
    )
    for term, category in mappings:
        if term in normalized:
            return category
    return "nao_classificado"

def mapa_category(record: dict) -> str:
    """Tipo do espaço primeiro, depois as áreas de atuação; sem match, é um espaço cultural."""
    for key in ("category", "type", "terms"):
        value = record.get(key)
        if value in (None, "", {}, []):
            continue
        category = canonical_category(value.get("area") if key == "terms" and isinstance(value, dict) else value)
        if category != "nao_classificado":
            return category
    return "espaco cultural"

def source_records(payload: dict, source: str) -> list[dict]:
    if source == "mapa":
        return payload.get("spaces", [])
    if isinstance(payload, dict) and payload.get("type") == "FeatureCollection":
        return payload.get("features", [])
    return payload.get("elements", []) if isinstance(payload, dict) else payload

def osm_address(tags: dict) -> str:
    address = first(tags, "addr:full", "address")
    if address:
        return clean_text(address)
    street = first(tags, "addr:street")
    number = first(tags, "addr:housenumber")
    locality = first(tags, "addr:suburb", "addr:city")
    street_line = " ".join(str(part) for part in (street, number) if part)
    return clean_text(", ".join(part for part in (street_line, locality) if part))

def mapa_address(record: dict) -> str:
    address = first(record, "address", "endereco", "address_line1")
    if address:
        return clean_text(address)
    parts = (
        first(record, "En_Nome_Logradouro"),
        first(record, "En_Num"),
        first(record, "En_Complemento"),
        first(record, "En_Bairro"),
        first(record, "En_Municipio"),
        first(record, "En_Estado"),
        first(record, "En_CEP"),
    )
    return clean_text(", ".join(str(part) for part in parts if part))

def normalize_one(raw: dict, source: str) -> dict | None:
    if source == "osm":
        props = raw.get("properties") or raw.get("tags") or {}
        tags = dict(props)
        name = first(props, "name", default=raw.get("name"))
        lat, lon = coords(raw, source)
        ident = first(raw, "id", default=(raw.get("properties") or {}).get("id"))
        osm_type = raw.get("type") or "feature"
        # A primeira tag com categoria conhecida vence (ex.: leisure=park além de tourism=attraction).
        category = next(
            (
                mapped for key in ("category", "tourism", "leisure", "amenity", "historic")
                if props.get(key) and (mapped := canonical_category(props[key])) != "nao_classificado"
            ),
            canonical_category(raw.get("nominatim_category") or "nao_classificado"),
        )
        # O fallback Nominatim do T2 traz o endereço só em display_name.
        address = osm_address(props) or clean_text(raw.get("display_name") or "")
        env_value = first(props, "environment", "ambiente")
        cost_value = first(props, "fee", "charge")
        price = first(props, "price")
        desc = first(props, "description", "description:pt")
        link = first(props, "website", "url")
    else:
        props = raw
        tags = {}
        name = first(raw, "name")
        lat, lon = coords(raw, source)
        ident = raw.get("id")
        osm_type = ""
        category = mapa_category(raw)
        address = mapa_address(raw)
        env_value = first(raw, "ambiente", "environment")
        cost_value = first(raw, "custo_tipo", "price")
        price = first(raw, "valor_estimado", "preco")
        desc = first(raw, "shortDescription", "description", "descricao")
        link = first(raw, "singleUrl", "url", "link")
    name = clean_text(name)
    if not name or not valid_coords(lat, lon):
        return None
    environment = canonical_env(env_value, tags)
    cost_type, amount = canonical_cost(cost_value, price)
    cost_inferred = False
    if cost_type == "nao_informado" and category in CATEGORIAS_GRATUITAS:
        cost_type, amount, cost_inferred = "gratis", 0.0, True
    acc = accessibility(props, tags)
    extras = list(acc["outros_itens"])
    if source == "osm":
        represented_tags = {
            "name", "addr:full", "address", "addr:street", "addr:housenumber",
            "addr:suburb", "addr:city", "opening_hours", "wheelchair",
            "ramp:wheelchair", "ramp", "indoor", "outdoor", "environment",
            "ambiente", "covered", "fee", "charge", "price", "description",
            "description:pt", "website", "url",
        }
        extras.extend(
            f"{key}={clean_text(value)}"
            for key, value in sorted(tags.items())
            if key not in represented_tags
            and not is_contact_tag(key)
            and value not in (None, "")
        )
    if source == "mapa":
        terms = raw.get("terms")
        if isinstance(terms, dict):
            for key, values in terms.items():
                if isinstance(values, list):
                    extras.extend(
                        f"{key}={clean_text(value)}"
                        for value in values
                        if value not in (None, "") and clean_text(value)
                    )
        for key in ("En_Bairro", "En_Municipio", "En_Estado", "En_CEP", "geoPais"):
            value = raw.get(key)
            if value not in (None, ""):
                extras.append(f"{key.lower()}={clean_text(value)}")
    if environment is None:
        environment = inferred_env(category)
        extras.append("ambiente_inferido=categoria")
    if cost_inferred:
        extras.append("custo_inferido=espaco_publico")
    address = clean_text(address) or ""
    if not address:
        address = ENDERECO_NAO_INFORMADO
        extras.append("endereco=nao_informado_na_fonte")
    duration, duration_reference = category_duration(category)
    extras.append(f"duracao_media_referencia={duration_reference}")
    extras = list(dict.fromkeys(extras))
    return {
        "fonte": "openstreetmap" if source == "osm" else "mapa_cultura",
        "id_origem": f"{osm_type}/{ident}" if source == "osm" and ident is not None else str(ident or ""),
        "tipo": "local_fixo", "nome": name, "categoria": str(category), "endereco": address,
        "latitude": lat, "longitude": lon, "ativo": True,
        "ambiente": environment, "custo_tipo": cost_type,
        "duracao_media_min": duration,
        "agenda_evento": None, "horario_funcionamento": horario(props, tags),
        "acessibilidade": acc,
        "valor_estimado": amount, "descricao": clean_text(desc) if desc else None,
        "link_origem": clean_text(link) if link else None,
        "tags_extras": extras,
    }

def _source_datetime(value: Any) -> datetime | None:
    if isinstance(value, dict):
        value = value.get("date")
    if not isinstance(value, str) or not value.strip():
        return None
    try:
        return datetime.fromisoformat(value.strip().replace("Z", "+00:00"))
    except ValueError:
        return None

def normalize_event(event: dict, occurrence: dict, space: dict | None) -> dict | None:
    if space is None:
        return None
    lat, lon = coords(space, "mapa")
    name = clean_text(event.get("name"))
    if not name or not valid_coords(lat, lon):
        return None

    start = _source_datetime(occurrence.get("startsAt")) or _source_datetime(occurrence.get("startsOn"))
    end = _source_datetime(occurrence.get("endsAt")) or _source_datetime(occurrence.get("endsOn"))
    if start is None:
        return None
    if end is None:
        end = start

    agenda = {"inicio": start.isoformat(), "fim": end.isoformat()}
    rule = occurrence.get("rule") if isinstance(occurrence.get("rule"), dict) else {}
    duration = number(rule.get("duration"))
    if duration is None or duration <= 0:
        duration = max(0, round((end - start).total_seconds() / 60))
    if duration <= 0:
        duration = DURACAO_PADRAO_MIN

    price = first(occurrence, "price", default=event.get("preco"))
    access = accessibility(space, {})
    extras = list(access["outros_itens"])
    terms = event.get("terms")
    if isinstance(terms, dict):
        for key, values in terms.items():
            if isinstance(values, list):
                extras.extend(
                    f"{key}={clean_text(value)}"
                    for value in values
                    if value not in (None, "") and clean_text(value)
                )
    price_info = occurrence.get("priceInfo")
    if price_info:
        extras.append(f"preco_info={clean_text(price_info)}")

    environment = canonical_env(
        first(space, "ambiente", "environment"),
        {},
    )
    if environment is None:
        environment = inferred_env(mapa_category(space))
        extras.append("ambiente_inferido=categoria")
    extras.append("duracao_media_referencia=ocorrencia")
    address = mapa_address(space)
    if not address:
        address = ENDERECO_NAO_INFORMADO
        extras.append("endereco=nao_informado_na_fonte")

    cost_type, amount = canonical_cost(price, price)
    return {
        "fonte": "mapa_cultura",
        "id_origem": f"event_occurrence/{occurrence.get('id', '')}",
        "tipo": "evento",
        "nome": name,
        "categoria": "evento",
        "endereco": address,
        "latitude": lat,
        "longitude": lon,
        "ativo": True,
        "ambiente": environment,
        "custo_tipo": cost_type,
        "duracao_media_min": int(duration),
        "agenda_evento": agenda,
        "horario_funcionamento": horario(space, {}),
        "acessibilidade": access,
        "valor_estimado": amount,
        "descricao": clean_text(first(event, "shortDescription", "longDescription")),
        "link_origem": clean_text(first(event, "singleUrl", "site", "url")),
        "tags_extras": list(dict.fromkeys(extras)),
    }

def dedupe(records: list[dict]) -> list[dict]:
    seen_ids: set[tuple] = set()
    seen_semantic: dict[tuple, dict] = {}
    result: list[dict] = []
    for row in records:
        source_id = (row["fonte"], row["id_origem"]) if row["id_origem"] else None
        if source_id is not None and source_id in seen_ids:
            continue
        event_date = (row.get("agenda_evento") or {}).get("inicio") if row["tipo"] == "evento" else None
        semantic_key = (
            row["tipo"],
            norm(row["nome"]),
            round(row["latitude"], 6),
            round(row["longitude"], 6),
            event_date,
        )
        duplicate = seen_semantic.get(semantic_key)
        if duplicate is not None:
            for field in ("ambiente", "endereco", "descricao", "link_origem"):
                if duplicate.get(field) in (None, "") and row.get(field) not in (None, ""):
                    duplicate[field] = row[field]
            if duplicate["custo_tipo"] == "nao_informado" and row["custo_tipo"] != "nao_informado":
                duplicate["custo_tipo"] = row["custo_tipo"]
                duplicate["valor_estimado"] = row["valor_estimado"]
            primary_access = duplicate["acessibilidade"]
            secondary_access = row["acessibilidade"]
            for field, unknown in (("selo", "nao_informada"), ("tem_rampa", "nao_informado")):
                if primary_access[field] == unknown and secondary_access[field] != unknown:
                    primary_access[field] = secondary_access[field]
            primary_access["outros_itens"] = list(dict.fromkeys(
                primary_access["outros_itens"] + secondary_access["outros_itens"]
            ))
            duplicate["tags_extras"] = list(dict.fromkeys(
                duplicate["tags_extras"]
                + row["tags_extras"]
                + [f"origem_secundaria={row['fonte']}/{row['id_origem']}"]
            ))
            if source_id is not None:
                seen_ids.add(source_id)
            continue
        if source_id is not None:
            seen_ids.add(source_id)
        seen_semantic[semantic_key] = row
        result.append(row)
    return result

def normalize_collection(
    mapa_payload: dict,
    osm_payload: dict | list | None = None,
    bbox: tuple[float, float, float, float] | None = None,
) -> tuple[list[dict], list[dict], dict[str, int]]:
    if not isinstance(mapa_payload, dict):
        raise ValueError("Mapa da Cultura deve ser um objeto JSON")
    mapa_metadata = mapa_payload.get("metadata") or {}
    mapa_timestamp = mapa_metadata.get("coletado_em") if isinstance(mapa_metadata, dict) else None
    all_rows: list[dict] = []
    stats: dict[str, int] = {}

    spaces = mapa_payload.get("spaces") or []
    map_spaces = [normalize_one(item, "mapa") for item in spaces]
    normalized_spaces = [row for row in map_spaces if row is not None]
    stats["mapa_espacos_brutos"] = len(spaces)
    stats["mapa_espacos_descartados_por_nome_ou_coordenada"] = len(spaces) - len(normalized_spaces)
    for row in normalized_spaces:
        row["atualizado_em"] = mapa_timestamp
        all_rows.append(row)

    events = mapa_payload.get("events") or []
    occurrences = mapa_payload.get("event_occurrences") or []
    spaces_by_id = {str(space.get("id")): space for space in spaces if space.get("id") is not None}
    events_by_id = {str(event.get("id")): event for event in events if event.get("id") is not None}
    normalized_events: list[dict] = []
    for occurrence in occurrences:
        event = events_by_id.get(str(occurrence.get("eventId")))
        space = spaces_by_id.get(str(occurrence.get("spaceId")))
        row = normalize_event(event, occurrence, space) if event is not None else None
        if row is not None:
            row["atualizado_em"] = mapa_timestamp
            normalized_events.append(row)
    stats["mapa_eventos_brutos"] = len(occurrences)
    stats["mapa_eventos_descartados_sem_evento_local_agenda"] = len(occurrences) - len(normalized_events)
    all_rows.extend(normalized_events)

    osm_raw_rows: list[dict] = []
    if osm_payload is not None:
        osm_raw_rows = source_records(osm_payload, "osm")
        osm_metadata = osm_payload.get("metadata", {}) if isinstance(osm_payload, dict) else {}
        osm_timestamp = osm_metadata.get("coletado_em") if isinstance(osm_metadata, dict) else None
        normalized_osm = [normalize_one(item, "osm") for item in osm_raw_rows]
        normalized_osm = [row for row in normalized_osm if row is not None]
        stats["osm_elementos_brutos"] = len(osm_raw_rows)
        stats["osm_elementos_descartados_por_nome_ou_coordenada"] = len(osm_raw_rows) - len(normalized_osm)
        for row in normalized_osm:
            row["atualizado_em"] = osm_timestamp or mapa_timestamp
        all_rows.extend(normalized_osm)
    else:
        stats["osm_elementos_brutos"] = 0
        stats["osm_elementos_descartados_por_nome_ou_coordenada"] = 0

    unique_rows = dedupe(all_rows)
    stats["duplicados_removidos"] = len(all_rows) - len(unique_rows)
    valid: list[dict] = []
    rejected: list[dict] = []
    if bbox is None and isinstance(mapa_metadata, dict) and norm(mapa_metadata.get("cidade")) == "porto alegre":
        bbox = PORTO_ALEGRE_BBOX
    for row in unique_rows:
        errors = validate(row)
        if bbox is not None and valid_coords(row["latitude"], row["longitude"]) and not inside_bbox(
            row["latitude"], row["longitude"], bbox
        ):
            errors.append("coordenadas fora da cidade coletada")
        if errors:
            rejected.append({**row, "_erros_validacao": errors})
        else:
            valid.append(row)
    return valid, rejected, stats

def validate(row: dict) -> list[str]:
    errors = []
    required = ["fonte", "id_origem", "tipo", "nome", "categoria", "endereco", "latitude", "longitude",
                "ativo", "atualizado_em", "ambiente", "custo_tipo", "duracao_media_min", "horario_funcionamento",
                "acessibilidade", "tags_extras"]
    errors += [f"campo obrigatório ausente: {k}" for k in required if row.get(k) is None]
    for field in ("fonte", "id_origem", "nome", "categoria", "endereco"):
        value = row.get(field)
        if isinstance(value, str) and not value.strip():
            errors.append(f"campo obrigatório vazio: {field}")
    if not isinstance(row.get("tags_extras"), list):
        errors.append("tags_extras deve ser lista")
    elif not all(isinstance(item, str) for item in row["tags_extras"]):
        errors.append("tags_extras deve conter apenas texto")
    if row.get("fonte") not in {"mapa_cultura", "openstreetmap"}:
        errors.append("fonte fora do domínio")
    if row.get("tipo") not in {"local_fixo", "evento"}:
        errors.append("tipo fora do domínio")
    if row.get("ativo") not in {True, False}:
        errors.append("ativo deve ser booleano")
    timestamp = row.get("atualizado_em")
    if timestamp is not None:
        try:
            datetime.fromisoformat(str(timestamp).replace("Z", "+00:00"))
        except ValueError:
            errors.append("atualizado_em deve estar em ISO 8601")
    if not valid_coords(row.get("latitude"), row.get("longitude")):
        errors.append("coordenadas fora dos limites")
    if row.get("ambiente") not in AMBIENTES:
        errors.append("ambiente ausente/fora do domínio (sem evidência na fonte)")
    if row.get("custo_tipo") not in CUSTOS:
        errors.append("custo_tipo fora do domínio")
    duration = row.get("duracao_media_min")
    if not isinstance(duration, int) or isinstance(duration, bool) or duration < 0:
        errors.append("duração deve ser um inteiro não negativo")
    if row.get("valor_estimado") is not None:
        amount = number(row["valor_estimado"])
        if amount is None or amount < 0:
            errors.append("valor_estimado deve ser numérico e não negativo")
    acc = row.get("acessibilidade") or {}
    if not isinstance(acc, dict):
        errors.append("acessibilidade deve ser objeto")
        acc = {}
    if acc.get("selo") not in SELLOS or acc.get("tem_rampa") not in RAMPAS:
        errors.append("acessibilidade fora do domínio")
    if not isinstance(acc.get("outros_itens"), list) or not all(
        isinstance(item, str) for item in acc.get("outros_itens", [])
    ):
        errors.append("acessibilidade.outros_itens deve ser lista de textos")
    horario = row.get("horario_funcionamento") or {}
    if not isinstance(horario, dict):
        errors.append("horario_funcionamento deve ser objeto")
        horario = {}
    if horario.get("status") not in {"estruturado", "texto_livre", "nao_informado"}:
        errors.append("horario_funcionamento.status fora do domínio")
    if horario.get("dias") is not None and not isinstance(horario["dias"], dict):
        errors.append("horario_funcionamento.dias deve ser objeto ou nulo")
    if row.get("tipo") == "evento":
        agenda = row.get("agenda_evento")
        if not isinstance(agenda, dict) or not agenda.get("inicio"):
            errors.append("evento exige agenda_evento.inicio")
        elif _source_datetime(agenda["inicio"]) is None:
            errors.append("agenda_evento.inicio deve ser ISO 8601")
        elif agenda.get("fim") and _source_datetime(agenda["fim"]) is None:
            errors.append("agenda_evento.fim deve ser ISO 8601")
        elif agenda.get("fim") and _source_datetime(agenda["fim"]) < _source_datetime(agenda["inicio"]):
            errors.append("agenda_evento.fim não pode anteceder o início")
    return errors

def main():
    repo = None
    script = Path(__file__).resolve()
    for directory in (script.parent, *script.parents):
        if (directory / "t1").is_dir() and (directory / "t2").is_dir():
            repo = directory
            break
    if repo is None:
        repo = Path.cwd().resolve()

    parser = argparse.ArgumentParser()
    parser.add_argument("--input", default=None)
    parser.add_argument("--osm", default=None, help="JSON Overpass/OSM (padrão: procura em t2/raw/)")
    parser.add_argument("--output-dir", default=None)
    args = parser.parse_args()
    input_path = Path(args.input).resolve() if args.input else (
        repo / "t2" / "raw" / "mapa_cultura_porto_alegre.json"
        if (repo / "t2" / "raw" / "mapa_cultura_porto_alegre.json").exists()
        else repo / "t2" / "samples" / "mapa_cultura_porto_alegre.json"
    )
    osm_candidates = (
        repo / "t2" / "raw" / "openstreetmap_porto_alegre.json",
        repo / "t2" / "raw" / "openstreetmap_porto_alegre_amostra_40.json",
        repo / "t2" / "samples" / "openstreetmap_porto_alegre_amostra_40.json",
        repo / "t2" / "samples" / "osm_porto_alegre.json",
    )
    osm_path = Path(args.osm).resolve() if args.osm else next(
        (path for path in osm_candidates if path.is_file()),
        None,
    )
    out = Path(args.output_dir).resolve() if args.output_dir else repo / "t1" / "processed"
    out.mkdir(parents=True, exist_ok=True)
    if not input_path.exists():
        raise FileNotFoundError(f"Arquivo de entrada não encontrado: {input_path}")
    mapa_payload = json.loads(input_path.read_text(encoding="utf-8"))
    osm_payload = json.loads(osm_path.read_text(encoding="utf-8")) if osm_path else None
    valid, rejected, stats = normalize_collection(mapa_payload, osm_payload)
    (out / "lugares_padronizados.json").write_text(json.dumps(valid, ensure_ascii=False, indent=2), encoding="utf-8")
    (out / "revisao_contrato.json").write_text(json.dumps(rejected, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Entradas: Mapa={input_path}; OSM={osm_path or 'não encontrado'}")
    print(
        f"Brutos: espaços={stats['mapa_espacos_brutos']}, "
        f"ocorrências={stats['mapa_eventos_brutos']}, OSM={stats['osm_elementos_brutos']}; "
        f"duplicados removidos={stats['duplicados_removidos']}"
    )
    print(
        f"Descartados por nome/coordenadas/ligação: "
        f"espaços={stats['mapa_espacos_descartados_por_nome_ou_coordenada']}, "
        f"eventos={stats['mapa_eventos_descartados_sem_evento_local_agenda']}, "
        f"OSM={stats['osm_elementos_descartados_por_nome_ou_coordenada']}"
    )
    print(f"Válidos para contrato: {len(valid)} | pendentes de revisão: {len(rejected)}")
    print(f"Saídas: {out}/lugares_padronizados.json e {out}/revisao_contrato.json")

if __name__ == "__main__":
    main()
