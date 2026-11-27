"""Leitura dos dados normalizados no Supabase (API REST do PostgREST)."""

from urllib.parse import urlparse

import httpx

from app.config import settings
from app.errors import DataSourceError

PAGE_SIZE = 1000  # limite padrão de linhas por requisição no Supabase
TIMEOUT_SECONDS = 10.0
LOCAL_HOSTS = {"localhost", "127.0.0.1"}


def validate_supabase_url(url: str) -> str:
    """Exige https; http só é aceito para o Supabase local (supabase start)."""
    parsed = urlparse(url)
    if parsed.scheme == "https" and parsed.hostname:
        return url.rstrip("/")
    if parsed.scheme == "http" and parsed.hostname in LOCAL_HOSTS:
        return url.rstrip("/")
    raise DataSourceError("SUPABASE_URL deve usar https")


async def fetch_active_rows(*, client: httpx.AsyncClient | None = None) -> list[dict]:
    if not settings.supabase_url or not settings.supabase_anon_key:
        raise DataSourceError("Supabase não configurado")

    url = f"{validate_supabase_url(settings.supabase_url)}/rest/v1/{settings.supabase_table}"
    headers = {
        "apikey": settings.supabase_anon_key,
        "Authorization": f"Bearer {settings.supabase_anon_key}",
    }

    own_client = client is None
    client = client or httpx.AsyncClient(timeout=TIMEOUT_SECONDS)
    rows: list[dict] = []
    try:
        offset = 0
        while True:
            params = {
                "select": "*",
                "ativo": "eq.true",
                "order": "fonte.asc,id_origem.asc",
                "limit": PAGE_SIZE,
                "offset": offset,
            }
            response = await client.get(url, params=params, headers=headers)
            response.raise_for_status()
            page = response.json()
            if not isinstance(page, list):
                raise DataSourceError("resposta inesperada do Supabase")
            rows.extend(page)
            if len(page) < PAGE_SIZE:
                return rows
            offset += PAGE_SIZE
    except (httpx.HTTPError, ValueError) as error:
        raise DataSourceError("falha ao consultar o Supabase") from error
    finally:
        if own_client:
            await client.aclose()
