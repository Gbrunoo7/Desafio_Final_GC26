"""Carrega os lugares ativos da fonte configurada e valida o contrato de cada um."""

import json
import logging
from pathlib import Path

from pydantic import ValidationError

from app.config import settings
from app.errors import DataSourceError
from app.schemas import Place
from app.services.supabase import fetch_active_rows

logger = logging.getLogger(__name__)


def parse_places(rows: list[dict]) -> list[Place]:
    """Valida cada registro; registros fora do contrato são descartados, não derrubam a API."""
    places = []
    invalid = 0
    for row in rows:
        try:
            places.append(Place.model_validate(row))
        except ValidationError:
            invalid += 1
    if invalid:
        logger.warning("%d registro(s) fora do contrato descartado(s)", invalid)
    return places


def load_local_rows(path: Path) -> list[dict]:
    try:
        rows = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise DataSourceError(f"não foi possível ler {path}") from error
    if not isinstance(rows, list):
        raise DataSourceError("o arquivo local deve conter uma lista de lugares")
    return rows


def resolve_source() -> str:
    if settings.data_source == "auto":
        return "supabase" if settings.supabase_url else "local"
    return settings.data_source


async def load_active_places() -> list[Place]:
    if resolve_source() == "supabase":
        rows = await fetch_active_rows()
    else:
        rows = load_local_rows(settings.local_data_path)
    return [place for place in parse_places(rows) if place.ativo]
