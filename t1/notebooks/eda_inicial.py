# %% [markdown]
# Limpeza inicial — dados brutos do Mapa da Cultura e OpenStreetMap
#
# Executável como script Python com células `# %%` (VS Code) ou em Jupyter.
# Execute a partir da raiz do repositório. Os dados brutos nunca são alterados.
# Saídas limpas e relatórios são gravados em `t1/processed/` e `t1/reports/`.

# %%
from pathlib import Path
from collections import Counter
from html.parser import HTMLParser
import json
import os
import re
import sys
import matplotlib.pyplot as plt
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
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from t1.notebooks.limpeza import normalize_collection, validate

def first_existing_path(*paths: Path) -> Path:
    return next((path for path in paths if path.is_file()), paths[0])

MAPA_PATH = first_existing_path(
    ROOT / "t2" / "raw" / "mapa_cultura_porto_alegre.json",
    ROOT / "t2" / "samples" / "mapa_cultura_porto_alegre.json",
)
OSM_PATH = first_existing_path(
    ROOT / "t2" / "raw" / "openstreetmap_porto_alegre.json",
    ROOT / "t2" / "samples" / "openstreetmap_porto_alegre_amostra_40.json",
    ROOT / "t2" / "raw" / "openstreetmap_porto_alegre_amostra_40.json",
    ROOT / "t2" / "samples" / "osm_porto_alegre.json",
)
OUTPUT_DIR = Path(os.environ.get("T1_OUTPUT_DIR", ROOT / "t1" / "processed")).resolve()
REPORT_DIR = Path(os.environ.get("T1_REPORT_DIR", ROOT / "t1" / "reports")).resolve()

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
print(f"Entrada Mapa da Cultura: {MAPA_PATH}")
print(f"Entrada OpenStreetMap: {OSM_PATH}" if osm_raw is not None else "Entrada OpenStreetMap: não encontrada (opcional)")
contract_valid, contract_review, normalization_stats = normalize_collection(mapa, osm_raw)
contract_rows = contract_valid + contract_review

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
        empty = pd.Series(index=df.index, dtype=object)
        lat = pd.to_numeric(df.get("lat", empty), errors="coerce")
        lon = pd.to_numeric(df.get("lon", empty), errors="coerce")
        # Áreas (way/relation) do Overpass trazem as coordenadas em center.lat/center.lon.
        lat = lat.fillna(pd.to_numeric(df.get("center.lat", empty), errors="coerce"))
        lon = lon.fillna(pd.to_numeric(df.get("center.lon", empty), errors="coerce"))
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
# arredondadas a 6 casas. Eventos sem ID usam igualdade da linha completa;
# ocorrências usam evento/espaço/data/horário quando esses campos existem.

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
    with_id = (
        result[id_cols].apply(lambda column: column.map(lambda value: not missing(value))).all(axis=1)
        if id_cols else pd.Series(False, index=result.index)
    )
    identified = result.loc[with_id].drop_duplicates(id_cols, keep="first") if id_cols else result.iloc[0:0]
    unidentified = result.loc[~with_id] if "id" in result else result
    combined = pd.concat([identified, unidentified], axis=0).sort_index()
    before = len(combined)
    combined = combined.drop_duplicates(["_dedupe_name", "_dedupe_lat", "_dedupe_lon"], keep="first")
    removed = len(df) - len(combined)
    return combined.drop(columns=["_dedupe_name", "_dedupe_lat", "_dedupe_lon"]), removed

def dedupe_by_columns(df, columns, fallback_columns=()):
    if df.empty:
        return df.copy(), 0
    keys = [c for c in columns if c in df.columns]
    has_id = (
        df[keys].apply(lambda column: column.map(lambda value: not missing(value))).all(axis=1)
        if keys else pd.Series(False, index=df.index)
    )
    identified = df[has_id].drop_duplicates(keys, keep="first") if keys else df.iloc[0:0]
    unidentified = df.loc[~has_id]
    fallback = [c for c in fallback_columns if c in df.columns]
    if fallback:
        has_fallback = unidentified[fallback].apply(
            lambda column: column.map(lambda value: not missing(value))
        ).all(axis=1)
        semantic = unidentified[has_fallback].drop_duplicates(fallback, keep="first")
        exact = unidentified.loc[~has_fallback].drop_duplicates(keep="first")
        unidentified = pd.concat([semantic, exact])
    else:
        unidentified = unidentified.drop_duplicates(keep="first")
    result = pd.concat([identified, unidentified]).sort_index()
    return result, len(df) - len(result)

def dedupe_events(df):
    if df.empty:
        return df.copy(), 0
    if "id" in df:
        with_id = df["id"].map(lambda value: not missing(value))
        identified = df[with_id].drop_duplicates(["id"], keep="first")
        unidentified = df[~with_id].copy()
    else:
        identified = df.iloc[0:0].copy()
        unidentified = df.copy()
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
clean_occurrences, occurrences_dups = dedupe_by_columns(
    occurrences,
    ["id"],
    fallback_columns=["eventId", "spaceId", "startsOn.date", "startsAt.date"],
)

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

def has_source_value(value):
    if value is None:
        return False
    if isinstance(value, str):
        return bool(value.strip())
    if isinstance(value, dict):
        return any(has_source_value(item) for item in value.values())
    if isinstance(value, (list, tuple, set)):
        return any(has_source_value(item) for item in value)
    try:
        return not bool(pd.isna(value))
    except (TypeError, ValueError):
        return True

def source_has_evidence(record, source, field):
    tags = record.get("tags") or record.get("properties") or {}
    if source == "openstreetmap":
        fields = {
            "Acessibilidade": (tags.get("wheelchair"), tags.get("ramp:wheelchair"), tags.get("ramp")),
            "Rampa": (tags.get("ramp:wheelchair"), tags.get("ramp")),
            "Custos/preços": (tags.get("fee"), tags.get("charge"), tags.get("price")),
            "Ambiente": (tags.get("environment"), tags.get("ambiente"), tags.get("indoor")),
            "Horários": (tags.get("opening_hours"),),
        }
        if field == "Ambiente" and tags.get("leisure") in {
            "park", "garden", "playground", "nature_reserve"
        }:
            return True
    else:
        fields = {
            "Acessibilidade": (record.get("acessibilidade"), record.get("acessibilidade_fisica")),
            "Rampa": (record.get("tem_rampa"), record.get("acessibilidade_fisica")),
            "Custos/preços": (
                record.get("custo_tipo"), record.get("price"),
                record.get("preco"), record.get("valor_estimado"),
            ),
            "Ambiente": (record.get("ambiente"), record.get("environment")),
            "Horários": (record.get("horario"), record.get("horario_funcionamento")),
        }
        if field == "Rampa":
            items = record.get("acessibilidade_fisica")
            return has_source_value(record.get("tem_rampa")) or (
                isinstance(items, list) and any("rampa" in str(item).casefold() for item in items)
            )
    return any(has_source_value(value) for value in fields[field])

def treated_has_evidence(record, field):
    access = record.get("acessibilidade") or {}
    if field == "Acessibilidade":
        return (
            access.get("selo") != "nao_informada"
            or access.get("tem_rampa") != "nao_informado"
            or has_source_value(access.get("outros_itens"))
        )
    if field == "Rampa":
        return (
            access.get("tem_rampa") != "nao_informado"
            or any("rampa" in str(item).casefold() for item in access.get("outros_itens", []))
        )
    if field == "Custos/preços":
        return record.get("custo_tipo") != "nao_informado"
    if field == "Ambiente":
        return record.get("ambiente") in {"aberto", "fechado", "misto"}
    return (record.get("horario_funcionamento") or {}).get("status") != "nao_informado"

raw_by_key = {}
for item in mapa.get("spaces", []):
    if item.get("id") is not None:
        raw_by_key[("mapa_cultura", str(item["id"]))] = item
for item in osm_elements(osm_raw):
    if item.get("id") is not None:
        raw_by_key[("openstreetmap", f"{item.get('type', 'feature')}/{item['id']}")] = item

field_names = ("Acessibilidade", "Rampa", "Custos/preços", "Ambiente", "Horários")
coverage_rows = []
local_contract_rows = [row for row in contract_rows if row.get("tipo") == "local_fixo"]
for source, label in (
    ("mapa_cultura", "Mapa da Cultura"),
    ("openstreetmap", "OpenStreetMap"),
):
    rows = [row for row in local_contract_rows if row["fonte"] == source]
    comparable = [
        (row, raw_by_key.get((row["fonte"], row["id_origem"])))
        for row in rows
    ]
    comparable = [(row, raw_record) for row, raw_record in comparable if raw_record is not None]
    for field in field_names:
        total = len(comparable)
        raw_count = sum(source_has_evidence(raw_record, source, field) for _, raw_record in comparable)
        treated_count = sum(treated_has_evidence(row, field) for row, _ in comparable)
        coverage_rows.append({
            "fonte": label,
            "campo": field,
            "comparaveis": total,
            "bruto_com_evidencia": raw_count,
            "bruto_percentual": round(100 * raw_count / total, 1) if total else 0,
            "tratado_padronizado": treated_count,
            "tratado_percentual": round(100 * treated_count / total, 1) if total else 0,
        })
coverage_report = pd.DataFrame(coverage_rows)

valid_counts = pd.Series(
    [row["fonte"] for row in contract_valid if row["tipo"] == "local_fixo"]
).value_counts()
review_counts = pd.Series(
    [row["fonte"] for row in contract_review if row["tipo"] == "local_fixo"]
).value_counts()
volume_report = pd.DataFrame([
    {
        "fonte": "Mapa da Cultura",
        "registros_brutos": len(spaces),
        "apos_filtros_e_dedupe": len(clean_spaces_mapa),
        "validos_contrato": int(valid_counts.get("mapa_cultura", 0)),
        "revisao_contrato": int(review_counts.get("mapa_cultura", 0)),
    },
    {
        "fonte": "OpenStreetMap",
        "registros_brutos": len(osm),
        "apos_filtros_e_dedupe": len(clean_osm),
        "validos_contrato": int(valid_counts.get("openstreetmap", 0)),
        "revisao_contrato": int(review_counts.get("openstreetmap", 0)),
    },
])
event_summary["validos_contrato"] = sum(
    row["tipo"] == "evento" for row in contract_valid
)
event_summary["revisao_contrato"] = sum(
    row["tipo"] == "evento" for row in contract_review
)

final_validation_errors = []
for row in contract_valid:
    errors = validate(row)
    if errors:
        final_validation_errors.append({
            "fonte": row.get("fonte"),
            "id_origem": row.get("id_origem"),
            "erros": errors,
        })
if final_validation_errors:
    raise ValueError(
        f"A saída final contém registros fora do contrato: {final_validation_errors[:5]}"
    )

contract_integrity_report = pd.DataFrame([{
    "registros_finais_avaliados": len(contract_valid),
    "conformes": len(contract_valid) - len(final_validation_errors),
    "com_erros": len(final_validation_errors),
    "pendentes_em_revisao_excluidos": len(contract_review),
    "conformidade_percentual": (
        100.0 if contract_valid else None
    ),
    "resultado": (
        "100% conforme" if contract_valid else "sem registros finais para certificar"
    ),
}])
review_reason_counts = Counter(
    error
    for row in contract_review
    for error in set(row.get("_erros_validacao", []))
)
review_reason_report = pd.DataFrame(
    [
        {"motivo": reason, "registros_com_motivo": count}
        for reason, count in review_reason_counts.most_common()
    ],
    columns=["motivo", "registros_com_motivo"],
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
print("\nComparativo de cobertura factual: bruto x padronizado")
print(coverage_report.to_string(index=False))
print("\nRegistros após normalização do contrato")
print(volume_report.to_string(index=False))
print("\nIntegridade do conjunto final")
print(contract_integrity_report.to_string(index=False))
print("\nMotivos de pendência no contrato")
print(review_reason_report.to_string(index=False))
print("Duplicados removidos pelo normalizador do contrato:", normalization_stats["duplicados_removidos"])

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
volume_report.to_csv(REPORT_DIR / "comparativo_bruto_tratado.csv", index=False)
coverage_report.to_csv(REPORT_DIR / "cobertura_campos_bruto_tratado.csv", index=False)
contract_integrity_report.to_csv(REPORT_DIR / "integridade_contrato.csv", index=False)
review_reason_report.to_csv(REPORT_DIR / "motivos_revisao_contrato.csv", index=False)

fig, axes = plt.subplots(1, 2, figsize=(15, 5))
volume_plot = volume_report.set_index("fonte")[
    ["registros_brutos", "apos_filtros_e_dedupe", "validos_contrato", "revisao_contrato"]
]
volume_plot.columns = ["Brutos", "Após filtros/deduplicação", "Válidos no contrato", "Em revisão"]
volume_plot.plot(
    kind="bar",
    ax=axes[0],
    rot=0,
    color=["#64748b", "#0ea5e9", "#16a34a", "#f59e0b"],
)
axes[0].set_title("Registros por etapa")
axes[0].set_xlabel("")
axes[0].set_ylabel("Quantidade de registros")
axes[0].legend(fontsize=8)
for container in axes[0].containers:
    axes[0].bar_label(container, fmt="%d", padding=2, fontsize=8)

plot_labels = [f"{row.fonte}\n{row.campo}" for row in coverage_report.itertuples()]
x_positions = list(range(len(coverage_report)))
bar_width = 0.38
raw_bars = axes[1].bar(
    [x - bar_width / 2 for x in x_positions],
    coverage_report["bruto_percentual"],
    width=bar_width,
    label="Fonte bruta com evidência",
    color="#64748b",
)
treated_bars = axes[1].bar(
    [x + bar_width / 2 for x in x_positions],
    coverage_report["tratado_percentual"],
    width=bar_width,
    label="Padronizado com evidência",
    color="#0ea5e9",
)
axes[1].set_title("Campos críticos com evidência")
axes[1].set_ylabel("Registros (%)")
axes[1].set_ylim(0, 110)
axes[1].set_xticks(x_positions, plot_labels, rotation=35, ha="right", fontsize=8)
axes[1].legend(fontsize=8)
axes[1].bar_label(raw_bars, fmt="%.0f%%", padding=2, fontsize=7)
axes[1].bar_label(treated_bars, fmt="%.0f%%", padding=2, fontsize=7)
fig.suptitle("Qualidade dos dados: Mapa da Cultura e OpenStreetMap")
integrity_status = contract_integrity_report.iloc[0]["resultado"]
fig.text(
    0.5,
    0.01,
    f"Contrato: {integrity_status} ({len(contract_valid)} finais; "
    f"{len(contract_review)} em revisão, fora do conjunto final)",
    ha="center",
    fontsize=9,
)
fig.tight_layout(rect=(0, 0.06, 1, 1))
fig.savefig(REPORT_DIR / "diagnostico_qualidade.png", dpi=160, bbox_inches="tight")
# No Jupyter/VS Code o gráfico aparece na célula. No terminal ele já foi salvo em PNG, e
# plt.show() abriria uma janela que trava o script até ser fechada.
if "ipykernel" in sys.modules:
    plt.show()
else:
    plt.close(fig)
print(f"\nDados processados: {OUTPUT_DIR}")
print(f"Relatórios: {REPORT_DIR}")
print("- comparativo_bruto_tratado.csv")
print("- cobertura_campos_bruto_tratado.csv")
print("- diagnostico_qualidade.png")
