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
    "biblioteca": 60, "restaurante": 75, "cafe": 45,
}
DURACAO_PADRAO_MIN = 60
AMBIENTES = {"aberto", "fechado", "misto"}
CUSTOS = {"gratis", "pago", "nao_informado"}
SELLOS = {"confirmada", "parcial", "nao_informada"}
RAMPAS = {"sim", "nao", "nao_informado"}
AMBIENTE_POR_CATEGORIA = {
    "aberto": (
        "parque", "praca", "praca de", "jardim", "jardins", "playground",
        "natureza", "trilha", "area verde", "espaco publico",
    ),
    "fechado": (
        "museu", "galeria", "centro cultural", "teatro", "cinema",
        "biblioteca", "arquivo", "shopping", "sala", "auditório",
    ),
    "misto": (
        "restaurante", "restaurantes", "bar", "bares", "pub", "cafeteria",
        "cafe", "espaco de show", "show", "evento", "cultural", "cervejaria",
        "brewery", "tap room",
    ),
}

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
        if value is not None and value != "":
            return value
    return default

def number(value):
    try:
        n = float(value)
        return n if n == n else None
    except (TypeError, ValueError):
        return None

def coords(record: dict, source: str):
    if source == "osm":
        geometry = record.get("geometry") or {}
        xy = geometry.get("coordinates") if isinstance(geometry, dict) else None
        if isinstance(xy, (list, tuple)) and len(xy) >= 2:
            return number(xy[1]), number(xy[0])
        return number(first(record, "lat", "center.lat")), number(first(record, "lon", "center.lon"))
    location = record.get("location") or {}
    return number(first(location, "latitude", default=record.get("latitude"))), number(first(location, "longitude", default=record.get("longitude")))

def valid_coords(lat, lon):
    return lat is not None and lon is not None and -90 <= lat <= 90 and -180 <= lon <= 180

def canonical_env(value: Any, tags: dict, category: str = "") -> str | None:
    text = norm(value)
    mapping = {"aberto": "aberto", "open": "aberto", "outdoor": "aberto",
               "fechado": "fechado", "indoor": "fechado", "closed": "fechado",
               "misto": "misto", "mixed": "misto"}
    if text in mapping:
        return mapping[text]
    category_text = norm(category)
    for environment, known_categories in AMBIENTE_POR_CATEGORIA.items():
        if any(known_category in category_text for known_category in known_categories):
            return environment
    indoor = norm(tags.get("indoor")) in {"yes", "room", "indoor"}
    covered = norm(tags.get("covered")) == "yes"
    if indoor and covered:
        return "misto"
    if indoor:
        return "fechado"
    if norm(tags.get("leisure")) in {"park", "garden", "playground", "nature_reserve"}:
        return "aberto"
    return None

def canonical_cost(value: Any, price: Any) -> tuple[str, float | None]:
    text = norm(value)
    amount = number(price)
    if text in {"free", "gratis", "no", "nao", "0"} or amount == 0:
        return "gratis", 0.0
    if text in {"yes", "paid", "pago", "sim"} or (amount is not None and amount > 0):
        return "pago", amount
    return "nao_informado", None

def accessibility(record: dict, tags: dict) -> dict:
    raw = norm(first(record, "acessibilidade", "wheelchair", default=""))
    wheelchair = norm(first(record, "wheelchair", default=tags.get("wheelchair", "")))
    ramp_raw = norm(first(record, "tem_rampa", "ramp", default=tags.get("ramp", "")))
    accessibility_items = record.get("acessibilidade_fisica")
    if isinstance(accessibility_items, list):
        ramp_text = norm(" ".join(str(item) for item in accessibility_items))
        if "rampa" in ramp_text:
            ramp_raw = "sim"
    yes = {"yes", "sim", "true", "1"}
    no = {"no", "nao", "false", "0"}
    ramp = "sim" if ramp_raw in yes else "nao" if ramp_raw in no else "nao_informado"
    if raw in yes or wheelchair in yes:
        seal = "confirmada"
    elif raw in {"partial", "parcial", "limited", "limitada"} or wheelchair in {"limited", "partial"}:
        seal = "parcial"
    else:
        seal = "nao_informada"
    known = {"wheelchair", "ramp", "indoor", "covered", "name", "opening_hours", "fee", "charge", "access"}
    extras = [f"{k}={v}" for k, v in sorted(tags.items()) if k not in known and v not in (None, "")]
    return {"selo": seal, "tem_rampa": ramp, "outros_itens": extras}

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
    normalized = norm(text)
    mappings = (
        ("museu", "museu"),
        ("galeria", "galeria"),
        ("centro cultural", "centro cultural"),
        ("teatro", "teatro"),
        ("cinema", "cinema"),
        ("biblioteca", "biblioteca"),
        ("parque", "parque"),
        ("praca", "praca"),
        ("restaurante", "restaurante"),
        ("cafe", "cafe"),
        ("cafeteria", "cafe"),
    )
    for term, category in mappings:
        if term in normalized:
            return category
    return normalized or "nao_classificado"

def source_records(payload: dict, source: str) -> list[dict]:
    if source == "mapa":
        return payload.get("spaces", [])
    if isinstance(payload, dict) and payload.get("type") == "FeatureCollection":
        return payload.get("features", [])
    return payload.get("elements", []) if isinstance(payload, dict) else payload

def normalize_one(raw: dict, source: str) -> dict | None:
    if source == "osm":
        props = raw.get("properties") or raw.get("tags") or {}
        tags = dict(props)
        name = first(props, "name", default=raw.get("name"))
        lat, lon = coords(raw, source)
        ident = raw.get("id") or raw.get("properties", {}).get("id")
        osm_type = raw.get("type") or "feature"
        category = first(props, "category", "tourism", "leisure", "amenity", "historic", default="nao_classificado")
        address = first(props, "addr:full", "address", default="")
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
        category = first(raw, "category", "terms", "type", default="nao_classificado")
        address = first(raw, "address", "endereco", default="")
        env_value = first(raw, "ambiente", "environment")
        cost_value = first(raw, "custo_tipo", "price")
        price = first(raw, "valor_estimado", "preco")
        desc = first(raw, "shortDescription", "description", "descricao")
        link = first(raw, "singleUrl", "url", "link")
    name = clean_text(name)
    if not name or not valid_coords(lat, lon):
        return None
    category = canonical_category(category)
    environment = canonical_env(env_value, tags, f"{category} {name}")
    cost_type, amount = canonical_cost(cost_value, price)
    acc = accessibility(props, tags)
    extras = list(acc["outros_itens"])
    if source == "mapa":
        terms = raw.get("terms")
        if isinstance(terms, dict):
            for key, values in terms.items():
                if isinstance(values, list):
                    extras.extend(f"{key}={clean_text(value)}" for value in values if value not in (None, ""))
        for key in ("En_Bairro", "En_Municipio", "En_Estado", "En_CEP", "geoPais"):
            value = raw.get(key)
            if value not in (None, ""):
                extras.append(f"{key.lower()}={clean_text(value)}")
    if environment is None:
        extras.append("ambiente=nao_informado_na_fonte")
    duration, duration_reference = category_duration(category)
    extras.append(f"duracao_media_referencia={duration_reference}")
    extras = list(dict.fromkeys(extras))
    return {
        "fonte": "openstreetmap" if source == "osm" else "mapa_cultura",
        "id_origem": f"{osm_type}/{ident}" if source == "osm" and ident is not None else str(ident or ""),
        "tipo": "local_fixo", "nome": name, "categoria": str(category), "endereco": clean_text(address) or "",
        "latitude": lat, "longitude": lon, "ativo": True,
        "ambiente": environment, "custo_tipo": cost_type,
        "duracao_media_min": duration,
        "agenda_evento": None, "horario_funcionamento": horario(props, tags),
        "acessibilidade": acc,
        "valor_estimado": amount, "descricao": clean_text(desc) if desc else None,
        "link_origem": clean_text(link) if link else None,
        "tags_extras": extras,
    }

def dedupe(records: list[dict]) -> list[dict]:
    seen: set[tuple] = set()
    result = []
    for row in records:
        key = (row["fonte"], row["id_origem"]) if row["id_origem"] else (
            row["fonte"], norm(row["nome"]), round(row["latitude"], 6), round(row["longitude"], 6))
        if key not in seen:
            seen.add(key)
            result.append(row)
    return result

def validate(row: dict) -> list[str]:
    errors = []
    required = ["fonte", "id_origem", "tipo", "nome", "categoria", "endereco", "latitude", "longitude",
                "ativo", "atualizado_em", "ambiente", "custo_tipo", "duracao_media_min", "horario_funcionamento",
                "acessibilidade", "tags_extras"]
    errors += [f"campo obrigatório ausente: {k}" for k in required if row.get(k) is None]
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
    if timestamp:
        try:
            datetime.fromisoformat(str(timestamp).replace("Z", "+00:00"))
        except ValueError:
            errors.append("atualizado_em deve estar em ISO 8601")
    if not valid_coords(row.get("latitude"), row.get("longitude")):
        errors.append("coordenadas fora dos limites")
    if row.get("ambiente") not in AMBIENTES: errors.append("ambiente ausente/fora do domínio (sem evidência para inferir)")
    if row.get("custo_tipo") not in CUSTOS: errors.append("custo_tipo fora do domínio")
    if row.get("duracao_media_min", -1) < 0: errors.append("duração inválida")
    acc = row.get("acessibilidade") or {}
    if acc.get("selo") not in SELLOS or acc.get("tem_rampa") not in RAMPAS: errors.append("acessibilidade fora do domínio")
    if not isinstance(acc.get("outros_itens"), list): errors.append("acessibilidade.outros_itens deve ser lista")
    horario = row.get("horario_funcionamento") or {}
    if horario.get("status") not in {"estruturado", "texto_livre", "nao_informado"}:
        errors.append("horario_funcionamento.status fora do domínio")
    if horario.get("dias") is not None and not isinstance(horario["dias"], dict):
        errors.append("horario_funcionamento.dias deve ser objeto ou nulo")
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
    parser.add_argument("--osm", default=None)
    parser.add_argument("--output-dir", default=None)
    args = parser.parse_args()
    input_path = Path(args.input).resolve() if args.input else (
        repo / "t2" / "raw" / "mapa_cultura_porto_alegre.json"
        if (repo / "t2" / "raw" / "mapa_cultura_porto_alegre.json").exists()
        else repo / "t2" / "samples" / "mapa_cultura_porto_alegre.json"
    )
    osm_path = Path(args.osm).resolve() if args.osm else None
    out = Path(args.output_dir).resolve() if args.output_dir else repo / "t1" / "processed"
    out.mkdir(parents=True, exist_ok=True)
    all_rows = []
    for path, source in [(input_path, "mapa"), *(([(osm_path, "osm")] if osm_path else []))]:
        if not path.exists():
            raise FileNotFoundError(f"Arquivo de entrada não encontrado: {path}")
        payload = json.loads(path.read_text(encoding="utf-8"))
        metadata = payload.get("metadata", {}) if isinstance(payload, dict) else {}
        atualizado_em = metadata.get("coletado_em") if isinstance(metadata, dict) else None
        raw_rows = source_records(payload, source)
        normalized = [r for item in raw_rows if (r := normalize_one(item, source)) is not None]
        for row in normalized:
            row["atualizado_em"] = atualizado_em
        all_rows.extend(dedupe(normalized))
    valid, rejected = [], []
    for row in all_rows:
        errors = validate(row)
        (rejected if errors else valid).append({**row, "_erros_validacao": errors} if errors else row)
    (out / "lugares_padronizados.json").write_text(json.dumps(valid, ensure_ascii=False, indent=2), encoding="utf-8")
    (out / "revisao_contrato.json").write_text(json.dumps(rejected, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Válidos para contrato: {len(valid)} | pendentes de revisão: {len(rejected)}")
    print(f"Saídas: {out}/lugares_padronizados.json e {out}/revisao_contrato.json")

if __name__ == "__main__":
    main()
