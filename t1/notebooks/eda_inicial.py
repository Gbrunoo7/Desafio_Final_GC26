# %% [markdown]
# Limpeza inicial — dados brutos do Mapa da Cultura e OpenStreetMap
#
# Executável como script Python com células `# %%` (VS Code) ou em Jupyter.
# Execute a partir da raiz do repositório. Os dados brutos nunca são alterados.
# Saídas limpas e relatórios são gravados em `t1/processed/` e `t1/reports/`.

# %%
from pathlib import Path
from html.parser import HTMLParser
import json
import re
import pandas as pd

def find_repo_root():
    candidates = []
    script_file = globals().get("__file__")
    if script_file:
        candidates.append(Path(script_file).resolve())
    candidates.append(Path.cwd().resolve())

    for candidate in candidates:
        start = candidate if candidate.is_dir() else candidate.parent
        for directory in (start, *start.parents):
            if (directory / "t1").is_dir() and (directory / "t2").is_dir():
                return directory
    raise FileNotFoundError(
        "Não foi possível localizar a raiz do repositório (pastas t1 e t2)."
    )


ROOT = find_repo_root()
MAPA_PATH = ROOT / "t2" / "samples" / "mapa_cultura_porto_alegre.json"
OSM_PATH = ROOT / "t2" / "samples" / "osm_porto_alegre.json"  # opcional
OUTPUT_DIR = ROOT / "t1" / "processed"
REPORT_DIR = ROOT / "t1" / "reports"

# %% [markdown]
# ## Carregamento e normalização de entrada
# Mapa da Cultura mantém espaços, eventos e ocorrências em coleções separadas.
# OSM pode ser exportado em Overpass JSON ou GeoJSON FeatureCollection.

# %%
def read_json(path: Path):
    if not path.exists():
        return None
    with path.open(encoding="utf-8") as f:
        return json.load(f)

mapa = read_json(MAPA_PATH)
osm_raw = read_json(OSM_PATH)
if mapa is None:
    raise FileNotFoundError(f"Amostra Mapa da Cultura não encontrada: {MAPA_PATH}")

spaces = pd.json_normalize(mapa.get("spaces", []), sep=".")
events = pd.json_normalize(mapa.get("events", []), sep=".")
occurrences = pd.json_normalize(mapa.get("event_occurrences", []), sep=".")

def osm_elements(raw):
    if raw is None:
        return []
    if isinstance(raw, dict) and "elements" in raw:
        return raw["elements"]
    if isinstance(raw, list):
        return raw
    if isinstance(raw, dict) and raw.get("type") == "FeatureCollection":
        return raw.get("features", [])
    raise ValueError("Formato OSM não reconhecido; esperado Overpass JSON ou GeoJSON FeatureCollection")

osm = pd.json_normalize(osm_elements(osm_raw), sep=".")

# %% [markdown]
# ## Sanitização conservadora de texto
# Remove marcação HTML e espaços excedentes, preservando o texto visível e
# decodificando entidades (&amp;, &nbsp; etc.). Não remove nem resume conteúdo.

# %%
class VisibleTextParser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.parts = []
    def handle_data(self, data):
        self.parts.append(data)

def clean_text(value):
    if not isinstance(value, str):
        return value
    parser = VisibleTextParser()
    try:
        parser.feed(value)
        parser.close()
        text = " ".join(parser.parts) if ("<" in value and ">" in value) else value
    except Exception:
        text = re.sub(r"<[^>]*>", " ", value)
    text = re.sub(r"\s+", " ", text).strip()
    return text

def sanitize_text_columns(df, preferred=None):
    result = df.copy()
    # Sanitiza todos os campos textuais para não deixar HTML em descrições
    # representadas com nomes de coluna diferentes entre fontes.
    for col in result.select_dtypes(include=["object", "string"]).columns:
        result[col] = result[col].map(clean_text)
    return result

# %% [markdown]
# ## Campos obrigatórios e coordenadas
# Para GeoJSON, coordinates segue [longitude, latitude]. Para Overpass, usa lat/lon.
# Latitude/longitude devem ser numéricas, presentes e dentro dos limites geográficos.

# %%
def missing(value):
    return pd.isna(value) or (isinstance(value, str) and not value.strip())

def coordinates(df, source):
    if source == "mapa":
        lat = pd.to_numeric(df.get("location.latitude", pd.Series(index=df.index, dtype=object)), errors="coerce")
        lon = pd.to_numeric(df.get("location.longitude", pd.Series(index=df.index, dtype=object)), errors="coerce")
    elif "geometry.coordinates" in df:
        coords = df["geometry.coordinates"]
        lon = pd.to_numeric(coords.map(lambda x: x[0] if isinstance(x, (list, tuple)) and len(x) >= 2 else None), errors="coerce")
        lat = pd.to_numeric(coords.map(lambda x: x[1] if isinstance(x, (list, tuple)) and len(x) >= 2 else None), errors="coerce")
    else:
        lat = pd.to_numeric(df.get("lat", pd.Series(index=df.index, dtype=object)), errors="coerce")
        lon = pd.to_numeric(df.get("lon", pd.Series(index=df.index, dtype=object)), errors="coerce")
    return lat, lon

def name_column(df, source):
    candidates = ["name", "tags.name", "properties.name"] if source == "osm" else ["name", "properties.name"]
    return next((c for c in candidates if c in df.columns), None)

def valid_location_mask(df, source):
    lat, lon = coordinates(df, source)
    return lat.notna() & lon.notna() & lat.between(-90, 90) & lon.between(-180, 180)

def filter_required(df, source):
    df = df.copy()
    name_col = name_column(df, source)
    if name_col is None:
        return df.iloc[0:0].copy(), len(df), len(df)
    has_name = df[name_col].map(lambda x: not missing(x))
    has_location = valid_location_mask(df, source)
    kept = df.loc[has_name & has_location].copy()
    return kept, int((~has_name).sum()), int((~has_location).sum())

# %% [markdown]
# ## Deduplicação
# Regra determinística: remove duplicatas por identificador estável primeiro
# (Mapa: id; OSM: type+id ou id), depois por nome normalizado + coordenadas
# arredondadas a 6 casas. Eventos: id; se ausente, nome + data/horário + espaço.
# Ocorrências são deduplicadas por id, ou por evento/espaço/data/horário.

# %%
def normalized_name(value):
    return re.sub(r"\s+", " ", str(value).casefold()).strip()

def dedupe_places(df, source):
    if df.empty:
        return df.copy(), 0
    result = df.copy()
    name_col = name_column(result, source)
    lat, lon = coordinates(result, source)
    result["_dedupe_name"] = result[name_col].map(normalized_name)
    result["_dedupe_lat"] = lat.round(6)
    result["_dedupe_lon"] = lon.round(6)
    if source == "mapa" and "id" in result:
        id_cols = ["id"]
    elif source == "osm" and "type" in result and "id" in result:
        id_cols = ["type", "id"]
    elif "id" in result:
        id_cols = ["id"]
    else:
        id_cols = []
    # Primeiro por ID válido; registros sem ID preservam-se até a chave semântica.
    with_id = result["id"].notna() if "id" in result else pd.Series(False, index=result.index)
    identified = result.loc[with_id].drop_duplicates(id_cols, keep="first") if id_cols else result.iloc[0:0]
    unidentified = result.loc[~with_id] if "id" in result else result
    combined = pd.concat([identified, unidentified], axis=0).sort_index()
    before = len(combined)
    combined = combined.drop_duplicates(["_dedupe_name", "_dedupe_lat", "_dedupe_lon"], keep="first")
    removed = len(df) - len(combined)
    return combined.drop(columns=["_dedupe_name", "_dedupe_lat", "_dedupe_lon"]), removed

def dedupe_by_columns(df, columns):
    if df.empty:
        return df.copy(), 0
    keys = [c for c in columns if c in df.columns]
    if not keys:
        return df.copy(), 0
    # IDs nulos não devem colapsar todos os registros num único grupo.
    identified = df[df[keys].notna().all(axis=1)].drop_duplicates(keys, keep="first")
    unidentified = df[~df.index.isin(identified.index)]
    # Para os sem chave, só eliminar linhas exatamente iguais.
    unidentified = unidentified.drop_duplicates(keep="first")
    result = pd.concat([identified, unidentified]).sort_index()
    return result, len(df) - len(result)

def dedupe_events(df):
    if df.empty:
        return df.copy(), 0
    if "id" in df:
        with_id = df["id"].notna()
        identified = df[with_id].drop_duplicates(["id"], keep="first")
        unidentified = df[~with_id].copy()
    else:
        identified = df.iloc[0:0].copy()
        unidentified = df.copy()
    name = next((c for c in ["name"] if c in df), None)
    semantic = [c for c in [name, "startsOn.date", "startsAt.date", "spaceId", "space.id"] if c]
    if semantic:
        unidentified = unidentified.drop_duplicates(semantic, keep="first")
    else:
        unidentified = unidentified.drop_duplicates(keep="first")
    result = pd.concat([identified, unidentified]).sort_index()
    return result, len(df) - len(result)

# %% [markdown]
# ## Aplicar limpeza e produzir validação antes/depois

# %%
spaces = sanitize_text_columns(spaces)
events = sanitize_text_columns(events)
occurrences = sanitize_text_columns(occurrences)
osm = sanitize_text_columns(osm)

clean_spaces_mapa, mapa_no_name, mapa_no_coords = filter_required(spaces, "mapa")
clean_spaces_mapa, mapa_dups = dedupe_places(clean_spaces_mapa, "mapa")
clean_osm, osm_no_name, osm_no_coords = filter_required(osm, "osm") if not osm.empty else (osm.copy(), 0, 0)
clean_osm, osm_dups = dedupe_places(clean_osm, "osm")
clean_events, events_dups = dedupe_events(events)
clean_occurrences, occurrences_dups = dedupe_by_columns(occurrences, ["id"])

# Eventos e ocorrências não têm necessariamente coordenadas próprias; são
# deduplicados, mas não descartados pelo filtro geográfico aplicado a lugares.
# Se eventos forem modelados como locais independentes, aplicar também a regra
# de coordenadas após o mapeamento de suas coordenadas para o schema canônico.

# %% [markdown]
# ## Relatórios de volume, integridade e lacunas

# %%
def quality_row(label, before, after, no_name=0, no_coords=0, duplicates=0):
    return {"dataset": label, "antes": len(before), "removidos_sem_nome": no_name,
            "removidos_sem_coordenadas_validas": no_coords,
            "removidos_duplicados": duplicates, "depois": len(after),
            "integridade_nome_localizacao": "válida" if all_required_valid(after, label) else "inválida"}

def all_required_valid(df, label):
    if df.empty:
        return True
    source = "osm" if label.startswith("OSM") else "mapa"
    col = name_column(df, source)
    return bool(col and df[col].map(lambda x: not missing(x)).all() and valid_location_mask(df, source).all())

summary = pd.DataFrame([
    quality_row("Mapa — espaços", spaces, clean_spaces_mapa, mapa_no_name, mapa_no_coords, mapa_dups),
    quality_row("OSM — locais", osm, clean_osm, osm_no_name, osm_no_coords, osm_dups),
])
event_summary = pd.DataFrame([
    {"dataset": "Mapa — eventos", "antes": len(events), "removidos_duplicados": events_dups, "depois": len(clean_events)},
    {"dataset": "Mapa — ocorrências", "antes": len(occurrences), "removidos_duplicados": occurrences_dups, "depois": len(clean_occurrences)},
])

def missing_count(df, candidates):
    col = next((c for c in candidates if c in df.columns), None)
    if df.empty:
        return 0, 0, col
    if col is None:
        return len(df), len(df), None
    return int(df[col].map(missing).sum()), len(df), col

def gaps(df, label, field_candidates):
    rows = []
    for field, candidates in field_candidates.items():
        absent, total, col = missing_count(df, candidates)
        rows.append({"dataset": label, "campo": field, "coluna": col or "não encontrada",
                     "ausentes": absent, "total": total,
                     "percentual_ausente": round(100 * absent / total, 1) if total else None})
    return rows

gap_report = pd.DataFrame(
    gaps(clean_spaces_mapa, "Mapa — espaços limpos", {
        "acessibilidade": ["acessibilidade", "acessibilidade_fisica"],
        "horários": ["horario", "opening_hours"], "custos/preços": ["preco", "price"]})
    + gaps(clean_osm, "OSM — locais limpos", {
        "acessibilidade": ["tags.wheelchair", "properties.wheelchair", "tags.ramp", "properties.ramp"],
        "horários": ["tags.opening_hours", "properties.opening_hours"],
        "custos/preços": ["tags.fee", "properties.fee", "tags.charge", "properties.charge"]})
)

# Verificação bloqueante: nenhum local limpo pode violar os critérios obrigatórios.
assert all_required_valid(clean_spaces_mapa, "Mapa — espaços")
assert all_required_valid(clean_osm, "OSM — locais")

print("VALIDAÇÃO DA HIGIENIZAÇÃO")
print(summary.to_string(index=False))
print("\nDeduplicação de eventos e ocorrências")
print(event_summary.to_string(index=False))
print("\nLacunas remanescentes de acessibilidade, horário e custo")
print(gap_report.to_string(index=False))

# %% [markdown]
# ## Exportar dados higienizados e relatórios
# Escreve novos arquivos; nunca sobrescreve as amostras brutas.

# %%
OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
REPORT_DIR.mkdir(parents=True, exist_ok=True)
clean_spaces_mapa.to_json(OUTPUT_DIR / "mapa_espacos_limpos.json", orient="records", force_ascii=False, indent=2)
clean_osm.to_json(OUTPUT_DIR / "osm_locais_limpos.json", orient="records", force_ascii=False, indent=2)
clean_events.to_json(OUTPUT_DIR / "mapa_eventos_deduplicados.json", orient="records", force_ascii=False, indent=2)
clean_occurrences.to_json(OUTPUT_DIR / "mapa_ocorrencias_deduplicadas.json", orient="records", force_ascii=False, indent=2)
summary.to_csv(REPORT_DIR / "validacao_limpeza.csv", index=False)
event_summary.to_csv(REPORT_DIR / "deduplicacao_eventos_ocorrencias.csv", index=False)
gap_report.to_csv(REPORT_DIR / "lacunas_pos_limpeza.csv", index=False)
print(f"\nDados processados: {OUTPUT_DIR}")
print(f"Relatórios: {REPORT_DIR}")
