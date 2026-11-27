"""Coleta dados brutos de espaços e eventos da API Mapas Culturais."""

from __future__ import annotations

import argparse
import json
from datetime import datetime, timezone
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
) -> dict[str, Any]:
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
    occurrences: list[dict[str, Any]] = []
    for start in range(0, len(space_ids), SPACE_ID_BATCH_SIZE):
        batch = space_ids[start : start + SPACE_ID_BATCH_SIZE]
        occurrences.extend(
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
