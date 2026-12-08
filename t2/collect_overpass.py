"""Coleta bruta de locais OSM por amenity e lazer via Overpass."""

from __future__ import annotations

import argparse
import json
import time
from datetime import datetime, timezone
from email.utils import parsedate_to_datetime
from pathlib import Path
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen


DEFAULT_OVERPASS_URL = "https://overpass-api.de/api/interpreter"
# Tentados em ordem quando nenhuma URL é informada; o Nominatim só entra se todos falharem.
OVERPASS_MIRRORS = (DEFAULT_OVERPASS_URL, "https://overpass.kumi.systems/api/interpreter")
DEFAULT_CITY = "Porto Alegre"
DEFAULT_STATE = "RS"
DEFAULT_ADMIN_LEVEL = "8"
# Em horário de fila o overpass-api.de pode levar ~1 min para consultas municipais.
REQUEST_TIMEOUT_SECONDS = 90
OVERPASS_SERVER_TIMEOUT_SECONDS = 80
MAX_RETRIES = 3
RETRY_DELAY_SECONDS = 2

PORTO_ALEGRE_BBOX = (-30.2576, -51.3000, -29.9050, -51.0100)
AMENITY_VALUES = (
    "restaurant",
    "bar",
    "cafe",
    "ice_cream",
    "fast_food",
    "food_court",
    "pub",
    "cinema",
    "arts_centre",
    "bbq",
    "marketplace",  # feiras e mercados (ex.: Brique da Redenção)
)
LEISURE_VALUES = ("park", "garden", "playground", "picnic_site", "nature_reserve")
ALLOWED_OSM_TAGS = {("amenity", value) for value in AMENITY_VALUES} | {
    ("leisure", value) for value in LEISURE_VALUES
}
DEFAULT_NOMINATIM_URL = "https://nominatim.openstreetmap.org/search"


def build_overpass_query(
    city: str = DEFAULT_CITY,
    bbox: tuple[float, float, float, float] | None = None,
    admin_level: str = DEFAULT_ADMIN_LEVEL,
) -> str:
    """Build a bounded Overpass query for amenity and leisure locations."""
    amenity_values = AMENITY_VALUES

    if bbox is not None:
        south, west, north, east = bbox
        scope = f"({south},{west},{north},{east})"
        amenity_elements = "\n".join(
            f'  nwr["amenity"="{amenity}"]{scope};'
            for amenity in amenity_values
        )
        return f'''[out:json][timeout:{OVERPASS_SERVER_TIMEOUT_SECONDS}];
(
{amenity_elements}
  nwr["leisure"="park"]{scope};
  nwr["leisure"="garden"]{scope};
  nwr["leisure"="playground"]{scope};
  nwr["leisure"="picnic_site"]{scope};
  nwr["leisure"="nature_reserve"]{scope};
);
out tags center;'''

    escaped_city = city.replace('"', '\\"')
    amenity_elements = "\n".join(
        f'  nwr["amenity"="{amenity}"](area.city);'
        for amenity in amenity_values
    )
    return f'''[out:json][timeout:{OVERPASS_SERVER_TIMEOUT_SECONDS}];
area["boundary"="administrative"]["name"="{escaped_city}"]["admin_level"="{admin_level}"]->.city;
(
{amenity_elements}
  nwr["leisure"="park"](area.city);
  nwr["leisure"="garden"](area.city);
  nwr["leisure"="playground"](area.city);
  nwr["leisure"="picnic_site"](area.city);
  nwr["leisure"="nature_reserve"](area.city);
);
out tags center;'''


def _retry_delay(error: BaseException, attempt: int) -> float:
    if isinstance(error, HTTPError) and error.headers is not None:
        retry_after = error.headers.get("Retry-After")
        if retry_after:
            try:
                return max(0.0, float(retry_after))
            except ValueError:
                try:
                    retry_at = parsedate_to_datetime(retry_after)
                except (TypeError, ValueError, OverflowError):
                    pass
                else:
                    if retry_at.tzinfo is None:
                        retry_at = retry_at.replace(tzinfo=timezone.utc)
                    return max(0.0, (retry_at - datetime.now(timezone.utc)).total_seconds())
    return RETRY_DELAY_SECONDS * (2 ** (attempt - 1))


def fetch_overpass(
    query: str,
    *,
    api_url: str = DEFAULT_OVERPASS_URL,
    timeout: int = REQUEST_TIMEOUT_SECONDS,
    max_retries: int = MAX_RETRIES,
) -> dict[str, Any]:
    """Execute one Overpass query with retries and explicit failure handling."""
    if timeout < 1:
        raise ValueError("timeout deve ser maior que zero")
    if max_retries < 1:
        raise ValueError("max_retries deve ser maior que zero")

    body = urlencode({"data": query}).encode("utf-8")
    request = Request(
        api_url,
        data=body,
        headers={
            "Accept": "application/json",
            "Content-Type": "application/x-www-form-urlencoded",
            "User-Agent": "itinerarios-personalizados-overpass/1.0",
        },
    )

    last_error: BaseException | None = None
    for attempt in range(1, max_retries + 1):
        try:
            with urlopen(request, timeout=timeout) as response:
                payload = json.load(response)
            if not isinstance(payload, dict):
                raise RuntimeError("Resposta inesperada: era esperado um objeto JSON")
            if not isinstance(payload.get("elements"), list):
                raise RuntimeError("Resposta inesperada: campo 'elements' não é uma lista")
            return payload
        except (HTTPError, URLError, TimeoutError, json.JSONDecodeError, RuntimeError) as error:
            last_error = error
            if attempt < max_retries:
                time.sleep(_retry_delay(error, attempt))

    raise RuntimeError(f"Falha ao consultar Overpass após {max_retries} tentativas: {last_error}") from last_error


def fetch_nominatim_fallback(
    *,
    bbox: tuple[float, float, float, float] | None,
    city: str,
    api_url: str = DEFAULT_NOMINATIM_URL,
    timeout: int = REQUEST_TIMEOUT_SECONDS,
) -> tuple[list[dict[str, Any]], str]:
    """Fallback Nominatim limitado a buscas de POIs no recorte informado."""
    if bbox is None:
        raise RuntimeError("Nominatim fallback exige um bounding box")

    south, west, north, east = bbox
    viewbox = f"{west},{north},{east},{south}"
    queries = (
        ("restaurant", "restaurant"), ("bar", "bar"), ("cafe", "cafe"),
        ("ice cream", "ice_cream"), ("fast food", "fast_food"), ("food court", "food_court"),
        ("pub", "pub"), ("cinema", "cinema"), ("arts centre", "arts_centre"), ("bbq", "bbq"),
        ("parque", "park"), ("praça", "park"), ("park", "park"),
    )
    elements: list[dict[str, Any]] = []

    for index, (query_text, category) in enumerate(queries):
        params = {
            "q": f"{query_text}, {city}",
            "format": "jsonv2",
            "bounded": "1",
            "viewbox": viewbox,
            "addressdetails": "1",
            "extratags": "1",
            "namedetails": "1",
            "limit": "40",
        }
        request = Request(
            f"{api_url}?{urlencode(params)}",
            headers={"Accept": "application/json", "User-Agent": "itinerarios-personalizados-overpass/1.0"},
        )
        try:
            with urlopen(request, timeout=timeout) as response:
                records = json.load(response)
            if not isinstance(records, list):
                raise RuntimeError("Resposta inesperada do Nominatim: era esperada uma lista")
        except (HTTPError, URLError, TimeoutError, json.JSONDecodeError, RuntimeError) as error:
            raise RuntimeError(f"Falha no fallback Nominatim para {category}: {error}") from error

        for record in records:
            if not isinstance(record, dict):
                continue
            try:
                lat = float(record["lat"])
                lon = float(record["lon"])
            except (KeyError, TypeError, ValueError):
                continue
            if not (south <= lat <= north and west <= lon <= east):
                continue

            osm_tag = (record.get("category"), record.get("type"))
            if osm_tag not in ALLOWED_OSM_TAGS:
                continue
            tags = dict(record.get("extratags") or {})
            tags.update({
                "name": record.get("name") or record.get("display_name") or "",
                osm_tag[0]: osm_tag[1],
            })
            elements.append({
                "type": record.get("osm_type") or "nominatim",
                "id": record.get("osm_id"),
                "lat": lat,
                "lon": lon,
                "tags": tags,
                "nominatim_category": category,
                "display_name": record.get("display_name"),
            })

        if index < len(queries) - 1:
            time.sleep(1)

    unique: dict[tuple[str, str], dict[str, Any]] = {}
    for element in elements:
        osm_type = str(element.get("type", "nominatim"))
        osm_id = str(element.get("id", ""))
        key = (osm_type, osm_id) if osm_id else (osm_type, str(element.get("display_name", "")))
        unique.setdefault(key, element)

    return list(unique.values()), "nominatim"


def collect_city(
    city: str = DEFAULT_CITY,
    state: str = DEFAULT_STATE,
    *,
    bbox: tuple[float, float, float, float] | None = PORTO_ALEGRE_BBOX,
    admin_level: str = DEFAULT_ADMIN_LEVEL,
    api_url: str | None = None,
    timeout: int = REQUEST_TIMEOUT_SECONDS,
    max_retries: int = MAX_RETRIES,
    bbox_query: bool = False,
) -> dict[str, Any]:
    """Collect raw Overpass records restricted to the target city.

    Por padrão o Overpass usa o limite oficial do município: o bbox de Porto Alegre inclui parte
    de Canoas e outras cidades vizinhas. O bbox fica apenas para --bbox.
    """
    query = build_overpass_query(city, bbox=bbox if bbox_query else None, admin_level=admin_level)
    errors: list[str] = []
    payload = None
    for effective_url in ((api_url,) if api_url else OVERPASS_MIRRORS):
        try:
            payload = fetch_overpass(
                query,
                api_url=effective_url,
                timeout=timeout,
                max_retries=max_retries,
            )
            break
        except RuntimeError as error:
            errors.append(f"{effective_url}: {error}")
    if payload is not None:
        elements = payload["elements"]
        effective_source = "overpass"
        fallback_used = False
    else:
        overpass_error = "; ".join(errors)
        elements, effective_source = fetch_nominatim_fallback(
            bbox=bbox,
            city=city,
            timeout=timeout,
        )
        effective_url = DEFAULT_NOMINATIM_URL
        fallback_used = True
        query = f"Fallback Nominatim após falha Overpass: {overpass_error}"

    if not all(isinstance(element, dict) for element in elements):
        raise RuntimeError("Resposta inesperada: todos os elementos devem ser objetos")

    return {
        "metadata": {
            "fonte": "openstreetmap",
            "api_url": effective_url,
            "cidade": city,
            "estado": state,
            "admin_level": admin_level,
            "bounding_box": list(bbox) if bbox is not None else None,
            "recorte": "bbox" if bbox_query or fallback_used else "municipio",
            "coletado_em": datetime.now(timezone.utc).isoformat(),
            "query_overpass": query,
            "fonte_coleta": effective_source,
            "fallback_nominatim": fallback_used,
        },
        "elements": elements,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Exporta registros brutos de cafeterias, parques, restaurantes e lazer do OpenStreetMap."
    )
    parser.add_argument("--city", default=DEFAULT_CITY, help="Município (padrão: Porto Alegre)")
    parser.add_argument("--state", default=DEFAULT_STATE, help="UF (padrão: RS)")
    parser.add_argument("--admin-level", default=DEFAULT_ADMIN_LEVEL)
    parser.add_argument("--api-url", default=None, help="URL do Overpass (padrão: tenta os espelhos conhecidos)")
    parser.add_argument("--bbox", help="BBox opcional: sul,oeste,norte,leste")
    parser.add_argument("--timeout", type=int, default=REQUEST_TIMEOUT_SECONDS)
    parser.add_argument("--max-retries", type=int, default=MAX_RETRIES)
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("t2/raw/openstreetmap_porto_alegre.json"),
    )
    args = parser.parse_args()

    bbox = PORTO_ALEGRE_BBOX
    if args.bbox:
        try:
            parts = tuple(float(value.strip()) for value in args.bbox.split(","))
            if len(parts) != 4:
                raise ValueError
            south, west, north, east = parts
            if south >= north or west >= east:
                raise ValueError
            bbox = (south, west, north, east)
        except ValueError:
            parser.error("--bbox deve ter quatro números: sul,oeste,norte,leste")

    result = collect_city(
        city=args.city,
        state=args.state,
        bbox=bbox,
        admin_level=args.admin_level,
        api_url=args.api_url,
        timeout=args.timeout,
        max_retries=args.max_retries,
        bbox_query=bool(args.bbox),
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"Coleta concluída: {len(result['elements'])} locais em {args.output}")


if __name__ == "__main__":
    main()
