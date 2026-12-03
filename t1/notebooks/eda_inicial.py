# %% [markdown]
# Análise exploratória inicial — dados brutos
#
# Notebook executável como script Python com células `# %%` (VS Code) ou convertível
# para Jupyter. Execute a partir da raiz do repositório. Não altera os dados de origem.
# Coloque a exportação do OSM no caminho configurado na célula de configuração.

# %%
from pathlib import Path
import json
import pandas as pd
try:
    from IPython.display import display, Markdown
except ModuleNotFoundError:
    def display(value):
        print(value)

    class Markdown:
        def __init__(self, value):
            self.value = value

        def __str__(self):
            return self.value

# Resolve a raiz do repositório a partir deste arquivo. Assim o caminho funciona
# tanto ao executar na raiz quanto ao executar a partir da pasta do notebook.
def find_repo_root():
    script_file = globals().get("__file__")
    candidates = []
    if script_file:
        candidates.append(Path(script_file).resolve())
    candidates.append(Path.cwd().resolve())

    for candidate in candidates:
        start = candidate if candidate.is_dir() else candidate.parent
        for directory in (start, *start.parents):
            if (directory / "t2").is_dir():
                return directory
    return Path.cwd().resolve()


ROOT = find_repo_root()
MAPA_PATH = ROOT / "t2" / "samples" / "mapa_cultura_porto_alegre.json"
# Ajuste para o nome/caminho da amostra bruta produzida pelo coletor OSM do T2.
OSM_PATH = ROOT / "t2" / "samples" / "osm_porto_alegre.json"

# %% [markdown]
# ## Leitura das amostras
# O Mapa da Cultura guarda espaços, eventos e ocorrências em coleções separadas.
# Para diagnóstico de lugares analisamos espaços e entidades OSM; eventos/ocorrências
# recebem tabelas próprias e não são misturados à contagem de espaços.

# %%
def read_json(path: Path):
    if not path.exists():
        return None
    with path.open(encoding="utf-8") as f:
        return json.load(f)

mapa = read_json(MAPA_PATH)
osm_raw = read_json(OSM_PATH)
if mapa is None:
    raise FileNotFoundError(f"Amostra Mapas Culturais não encontrada: {MAPA_PATH}")

spaces = pd.json_normalize(mapa.get("spaces", []), sep=".")
# A ocorrência e o evento são unidades distintas; reportados separadamente.
events = pd.json_normalize(mapa.get("events", []), sep=".")
occurrences = pd.json_normalize(mapa.get("event_occurrences", []), sep=".")

# OSM Overpass pode vir como {elements:[...]}, lista, ou exportação GeoJSON.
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

osm_records = osm_elements(osm_raw)
osm = pd.json_normalize(osm_records, sep=".")

# %% [markdown]
# ## Padronização mínima para medir qualidade
# Apenas para diagnóstico: strings em branco são consideradas ausentes. Nenhuma
# imputação ou regra de limpeza é aplicada.

# %%
def missing_mask(series):
    return series.isna() | series.astype("string").str.strip().eq("").fillna(False)

def first_column(df, names):
    return next((name for name in names if name in df.columns), None)

def exact_duplicate_count(df):
    if df.empty:
        return 0

    def normalize(value):
        if isinstance(value, (list, dict)):
            return json.dumps(value, ensure_ascii=False, sort_keys=True)
        return value

    normalized = pd.DataFrame({
        column: df[column].map(normalize)
        for column in df.columns
    })
    return int(normalized.duplicated().sum())

def coordinates(df, source):
    if df.empty:
        return pd.Series(dtype="float64"), pd.Series(dtype="float64")
    if source == "mapa":
        lat_col, lon_col = "location.latitude", "location.longitude"
        lat = pd.to_numeric(df[lat_col], errors="coerce") if lat_col in df else pd.Series(float("nan"), index=df.index)
        lon = pd.to_numeric(df[lon_col], errors="coerce") if lon_col in df else pd.Series(float("nan"), index=df.index)
    elif source == "osm":
        if "geometry.coordinates" in df:
            # GeoJSON é [longitude, latitude].
            lon = pd.to_numeric(df["geometry.coordinates"].map(lambda x: x[0] if isinstance(x, list) and len(x)>1 else None), errors="coerce")
            lat = pd.to_numeric(df["geometry.coordinates"].map(lambda x: x[1] if isinstance(x, list) and len(x)>1 else None), errors="coerce")
        else:
            lat = pd.to_numeric(df["lat"], errors="coerce") if "lat" in df else pd.Series(float("nan"), index=df.index)
            lon = pd.to_numeric(df["lon"], errors="coerce") if "lon" in df else pd.Series(float("nan"), index=df.index)
    else:
        return (pd.Series(float("nan"), index=df.index), pd.Series(float("nan"), index=df.index))
    return lat, lon

def profile(df, label, source, key_cols):
    if df.empty:
        return {"fonte": label, "registros": 0, "duplicados_exatos": 0, "duplicados_chave": 0,
                "incompletos_nome": 0, "sem_localizacao": 0, "coordenadas_invalidas": 0}
    # Duplicidade exata e por identificador de origem são métricas distintas.
    key_cols = [c for c in key_cols if c in df.columns]
    dup_key = int(df.duplicated(key_cols, keep="first").sum()) if key_cols else 0
    name_col = first_column(df, ["name", "tags.name", "properties.name"])
    lat, lon = coordinates(df, source)
    has_both = lat.notna() & lon.notna()
    valid = has_both & lat.between(-90, 90) & lon.between(-180, 180)
    return {"fonte": label, "registros": len(df), "duplicados_exatos": exact_duplicate_count(df),
            "duplicados_chave": dup_key,
            "incompletos_nome": int(missing_mask(df[name_col]).sum()) if name_col else len(df),
            "sem_localizacao": int((~has_both).sum()),
            "coordenadas_invalidas": int((has_both & ~valid).sum())}

# OSM: IDs Overpass são únicos por tipo + id; GeoJSON não tem chave universal.
osm_keys = ["type", "id"] if "type" in osm and "id" in osm else (["id"] if "id" in osm else [])
summary = pd.DataFrame([
    profile(spaces, "Mapa da Cultura — espaços", "mapa", ["id"]),
    profile(osm, "OpenStreetMap — elementos", "osm", osm_keys),
])
display(summary)

# %% [markdown]
# ## Campos críticos e lacunas
# Para OSM, acessibilidade/horário/custo são tags sob `tags.*` no formato Overpass;
# GeoJSON pode usar `properties.*`. No Mapa, os campos relevantes são `acessibilidade`,
# `acessibilidade_fisica`, `horario` e `preco`/preço de ocorrência.

# %%
def completeness_table(df, label, fields):
    rows = []
    for semantic, candidates in fields.items():
        col = first_column(df, candidates)
        if df.empty:
            n_missing = n_total = 0
        elif col is None:
            n_total, n_missing = len(df), len(df)
        else:
            n_total, n_missing = len(df), int(missing_mask(df[col]).sum())
        rows.append({"fonte": label, "campo": semantic, "coluna_encontrada": col or "não encontrada",
                     "ausentes": n_missing, "total": n_total,
                     "%_ausentes": round(100*n_missing/n_total, 1) if n_total else None})
    return rows

map_fields = {
    "nome": ["name"], "acessibilidade": ["acessibilidade", "acessibilidade_fisica"],
    "horário": ["horario"], "custo/preço": ["preco"],
    "latitude": ["location.latitude"], "longitude": ["location.longitude"],
}
osm_fields = {
    "nome": ["tags.name", "properties.name", "name"],
    "acessibilidade": ["tags.wheelchair", "properties.wheelchair", "tags.ramp", "properties.ramp"],
    "horário": ["tags.opening_hours", "properties.opening_hours"],
    "custo/preço": ["tags.fee", "properties.fee", "tags.charge", "properties.charge"],
    "latitude": ["lat", "geometry.coordinates"], "longitude": ["lon", "geometry.coordinates"],
}
quality = pd.DataFrame(completeness_table(spaces, "Mapa da Cultura — espaços", map_fields)
                       + completeness_table(osm, "OpenStreetMap — elementos", osm_fields))
display(quality)

# Cobertura separada para eventos e ocorrências Mapa da Cultura.
event_quality = pd.DataFrame(
    completeness_table(events, "Mapa — eventos", {"nome": ["name"], "preço do evento": ["preco"]})
    + completeness_table(occurrences, "Mapa — ocorrências", {
        "data inicial": ["startsOn.date"], "horário inicial": ["startsAt.date"],
        "custo/preço": ["price"], "espaço associado": ["spaceId", "space"]})
)
display(event_quality)

# %% [markdown]
# ## Diagnóstico automatizado e registros para inspeção
# Duplicidade semântica (nomes/endereço parecidos) exige regras de normalização e
# geoespaciais; esta etapa reporta duplicatas exatas e de ID, sem fundir registros.

# %%
print("DIAGNÓSTICO INICIAL")
for row in summary.to_dict("records"):
    print(f"{row['fonte']}: {row['registros']} registros; {row['duplicados_exatos']} duplicados exatos; "
          f"{row['duplicados_chave']} IDs duplicados; {row['incompletos_nome']} sem nome; "
          f"{row['sem_localizacao']} sem coordenadas completas; {row['coordenadas_invalidas']} coordenadas fora dos limites.")
print("\nLacunas principais: consulte as tabelas acima para acessibilidade, horário e custo.")

# Mostra amostras de linhas sem coordenadas ou com coordenadas inválidas.
def location_issues(df, source):
    lat, lon = coordinates(df, source)
    bad = lat.isna() | lon.isna() | ~lat.between(-90, 90) | ~lon.between(-180, 180)
    preferred = [c for c in ["id", "name", "tags.name", "properties.name", "location.latitude", "location.longitude", "lat", "lon"] if c in df]
    return df.loc[bad, preferred].head(20)

display(Markdown("### Mapa da Cultura — amostra sem localização válida"))
display(location_issues(spaces, "mapa"))
display(Markdown("### OpenStreetMap — amostra sem localização válida"))
display(location_issues(osm, "osm"))

# %% [markdown]
# ## Exportação do diagnóstico
# Os CSVs permitem anexar métricas ao issue/PR sem alterar amostras brutas.

# %%
REPORT_DIR = ROOT / "t1/reports"
REPORT_DIR.mkdir(parents=True, exist_ok=True)
summary.to_csv(REPORT_DIR / "resumo_qualidade.csv", index=False)
quality.to_csv(REPORT_DIR / "lacunas_campos_criticos.csv", index=False)
event_quality.to_csv(REPORT_DIR / "lacunas_eventos_ocorrencias.csv", index=False)
print(f"Relatórios gravados em {REPORT_DIR}")
