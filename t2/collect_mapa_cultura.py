"""Coleta dados brutos de espaços e eventos da API Mapas Culturais."""

from __future__ import annotations

import argparse
import json
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen


DEFAULT_API_BASE_URL = "https://mapa.cultura.gov.br/api"
DEFAULT_CITY = "Porto Alegre"
DEFAULT_STATE = "RS"
DEFAULT_PAGE_SIZE = 100
SPACE_ID_BATCH_SIZE = 50
REQUEST_TIMEOUT_SECONDS = 30
CITY_TIMEZONE = timezone(timedelta(hours=-3))


def _api_date(value: Any) -> date | None:
    if isinstance(value, dict):
        value = value.get("date")
    if not isinstance(value, str):
        return None

    try:
        return datetime.fromisoformat(value.replace("Z", "+00:00")).date()
    except ValueError:
        try:
            return date.fromisoformat(value[:10])
        except ValueError:
            return None


def _is_current_or_future_occurrence(
    occurrence: dict[str, Any],
    reference_date: date,
) -> bool:
    starts_on = _api_date(occurrence.get("startsOn")) or _api_date(
        occurrence.get("startsAt")
    )
    if starts_on is None:
        return False
    if starts_on >= reference_date:
        return True

    frequency = occurrence.get("frequency")
    if frequency and frequency != "once":
        until = _api_date(occurrence.get("until"))
        return until is None or until >= reference_date

    ends_on = _api_date(occurrence.get("endsOn")) or _api_date(
        occurrence.get("endsAt")
    )
    return ends_on is not None and ends_on >= reference_date


def fetch_all(
    endpoint: str,
    params: dict[str, str],
    *,
    api_base_url: str = DEFAULT_API_BASE_URL,
    page_size: int = DEFAULT_PAGE_SIZE,
    timeout: int = REQUEST_TIMEOUT_SECONDS,
) -> list[dict[str, Any]]:
    if page_size < 1:
        raise ValueError("page_size deve ser maior que zero")

    records: list[dict[str, Any]] = []
    page = 1

    while True:
        query = {**params, "@limit": str(page_size), "@page": str(page)}
        url = f"{api_base_url.rstrip('/')}/{endpoint}?{urlencode(query)}"
        request = Request(
            url,
            headers={
                "Accept": "application/json",
                "User-Agent": "itinerarios-personalizados-collector/1.0",
            },
        )

        try:
            with urlopen(request, timeout=timeout) as response:
                page_records = json.load(response)
        except (HTTPError, URLError, TimeoutError, json.JSONDecodeError) as error:
            raise RuntimeError(f"Falha ao consultar {endpoint}, página {page}: {error}") from error

        if not isinstance(page_records, list):
            raise RuntimeError(
                f"Resposta inesperada de {endpoint}, página {page}: era esperada uma lista"
            )
        if not all(isinstance(record, dict) for record in page_records):
            raise RuntimeError(
                f"Resposta inesperada de {endpoint}, página {page}: "
                "cada registro deve ser um objeto"
            )

        records.extend(page_records)
        if len(page_records) < page_size:
            return records
        page += 1


def collect_city(
    city: str = DEFAULT_CITY,
    state: str = DEFAULT_STATE,
    *,
    api_base_url: str = DEFAULT_API_BASE_URL,
    page_size: int = DEFAULT_PAGE_SIZE,
    timeout: int = REQUEST_TIMEOUT_SECONDS,
    reference_date: date | None = None,
) -> dict[str, Any]:
    if reference_date is None:
        reference_date = datetime.now(CITY_TIMEZONE).date()
    spaces = fetch_all(
        "space/find",
        {
            "En_Municipio": f"EQ({city})",
            "En_Estado": f"EQ({state})",
            "@select": "*",
            "@order": "id ASC",
        },
        api_base_url=api_base_url,
        page_size=page_size,
        timeout=timeout,
    )

    space_ids = [str(space["id"]) for space in spaces if "id" in space]
    all_occurrences: list[dict[str, Any]] = []
    for start in range(0, len(space_ids), SPACE_ID_BATCH_SIZE):
        batch = space_ids[start : start + SPACE_ID_BATCH_SIZE]
        all_occurrences.extend(
            fetch_all(
                "eventOccurrence/find",
                {
                    "spaceId": f"IN({','.join(batch)})",
                    "@select": "*",
                    "@order": "id ASC",
                },
                api_base_url=api_base_url,
                page_size=page_size,
                timeout=timeout,
            )
        )

    occurrences = [
        occurrence
        for occurrence in all_occurrences
        if _is_current_or_future_occurrence(occurrence, reference_date)
    ]
    event_ids = sorted({str(item["eventId"]) for item in occurrences if "eventId" in item})
    events: list[dict[str, Any]] = []
    for start in range(0, len(event_ids), SPACE_ID_BATCH_SIZE):
        batch = event_ids[start : start + SPACE_ID_BATCH_SIZE]
        events.extend(
            fetch_all(
                "event/find",
                {
                    "id": f"IN({','.join(batch)})",
                    "@select": "*",
                    "@order": "id ASC",
                },
                api_base_url=api_base_url,
                page_size=page_size,
                timeout=timeout,
            )
        )

    return {
        "metadata": {
            "api_base_url": api_base_url.rstrip("/"),
            "cidade": city,
            "estado": state,
            "coletado_em": datetime.now(timezone.utc).isoformat(),
            "data_referencia": reference_date.isoformat(),
            "fuso_horario_referencia": "UTC-03:00",
        },
        "spaces": spaces,
        "events": events,
        "event_occurrences": occurrences,
    }


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Exporta registros brutos de espaços e eventos do Mapas Culturais."
    )
    parser.add_argument("--city", default=DEFAULT_CITY, help="Município (padrão: Porto Alegre)")
    parser.add_argument("--state", default=DEFAULT_STATE, help="UF (padrão: RS)")
    parser.add_argument("--api-base-url", default=DEFAULT_API_BASE_URL)
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("t2/raw/mapa_cultura_porto_alegre.json"),
        help="Arquivo JSON de saída",
    )
    parser.add_argument("--page-size", type=int, default=DEFAULT_PAGE_SIZE)
    args = parser.parse_args()

    result = collect_city(
        city=args.city,
        state=args.state,
        api_base_url=args.api_base_url,
        page_size=args.page_size,
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(
        f"Coleta concluída: {len(result['spaces'])} espaços, "
        f"{len(result['events'])} eventos e "
        f"{len(result['event_occurrences'])} ocorrências em {args.output}"
    )


if __name__ == "__main__":
    main()
