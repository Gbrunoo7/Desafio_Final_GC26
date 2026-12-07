"""Grava os lugares limpos pelo T1 no Supabase (upsert) e inativa eventos vencidos.

Fluxo 1 do MVP: coleta (T2) -> limpeza (T1) -> este script.

- Upsert pela chave estável (fonte, id_origem), em lotes, via PostgREST.
- `atualizado_em` recebe o horário desta sincronização.
- Eventos cujo fim (ou início, sem fim) já passou são enviados com `ativo = false`, e os
  que já estão no banco e venceram desde a última execução também são inativados.

Usa a chave service_role, que ignora RLS: ela fica só nos secrets do GitHub
(`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`), nunca no app nem no backend.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any
from urllib.error import HTTPError, URLError
from urllib.parse import quote, urlparse
from urllib.request import Request, urlopen

REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_INPUT = REPO_ROOT / "t1" / "processed" / "lugares_padronizados.json"
DEFAULT_TABLE = "lugares"
BATCH_SIZE = 500
REQUEST_TIMEOUT_SECONDS = 30
# Porto Alegre não tem horário de verão desde 2019; as agendas do Mapa da Cultura usam -03:00.
LOCAL_TZ = timezone(timedelta(hours=-3))

# Colunas da tabela (t2/supabase/schema.sql). Qualquer outra chave é descartada.
COLUMNS = (
    "fonte", "id_origem", "tipo", "nome", "categoria", "endereco", "latitude", "longitude",
    "ativo", "atualizado_em", "ambiente", "custo_tipo", "duracao_media_min", "agenda_evento",
    "horario_funcionamento", "acessibilidade", "valor_estimado", "descricao", "link_origem",
    "tags_extras",
)


def _parse_datetime(value: Any) -> datetime | None:
    if not isinstance(value, str) or not value.strip():
        return None
    try:
        parsed = datetime.fromisoformat(value.strip().replace("Z", "+00:00"))
    except ValueError:
        return None
    return parsed if parsed.tzinfo else parsed.replace(tzinfo=LOCAL_TZ)


def event_expired(row: dict, now: datetime) -> bool:
    if row.get("tipo") != "evento":
        return False
    agenda = row.get("agenda_evento") or {}
    end = _parse_datetime(agenda.get("fim")) or _parse_datetime(agenda.get("inicio"))
    return end is not None and end < now


def prepare_rows(rows: list[dict], now: datetime) -> list[dict]:
    """Mantém só as colunas do contrato, carimba a sincronização e inativa eventos vencidos."""
    synced_at = now.isoformat()
    prepared = []
    for row in rows:
        clean = {column: row.get(column) for column in COLUMNS}
        clean["atualizado_em"] = synced_at
        clean["tags_extras"] = list(clean.get("tags_extras") or [])
        if event_expired(row, now):
            clean["ativo"] = False
        prepared.append(clean)
    return prepared


class SupabaseWriter:
    def __init__(self, url: str, service_key: str, table: str = DEFAULT_TABLE, timeout: int = REQUEST_TIMEOUT_SECONDS):
        parsed = urlparse(url)
        if parsed.scheme != "https" and parsed.hostname not in ("localhost", "127.0.0.1"):
            raise ValueError("SUPABASE_URL deve usar https")
        self.base = f"{url.rstrip('/')}/rest/v1/{table}"
        self.timeout = timeout
        # Chave legada (JWT "eyJ...") vai também como Bearer; a nova (sb_secret_...) só em apikey.
        self.headers = {"apikey": service_key, "Content-Type": "application/json"}
        if service_key.startswith("eyJ"):
            self.headers["Authorization"] = f"Bearer {service_key}"

    def _send(self, method: str, url: str, body: Any, prefer: str) -> None:
        request = Request(
            url,
            data=json.dumps(body, ensure_ascii=False).encode("utf-8"),
            headers={**self.headers, "Prefer": prefer},
            method=method,
        )
        try:
            with urlopen(request, timeout=self.timeout) as response:
                response.read()
        except HTTPError as error:
            # O corpo do erro do PostgREST explica a trava violada; não contém a chave.
            detail = error.read().decode("utf-8", "replace")[:500]
            raise RuntimeError(f"Supabase respondeu HTTP {error.code}: {detail}") from error
        except (URLError, TimeoutError) as error:
            raise RuntimeError(f"Falha de conexão com o Supabase: {error}") from error

    def upsert(self, rows: list[dict], batch_size: int | None = None) -> int:
        batch_size = batch_size or BATCH_SIZE
        url = f"{self.base}?on_conflict=fonte,id_origem"
        for start in range(0, len(rows), batch_size):
            self._send("POST", url, rows[start:start + batch_size], "resolution=merge-duplicates,return=minimal")
        return len(rows)

    def deactivate_expired_events(self, now: datetime) -> None:
        """Inativa no banco eventos cujo fim já passou (comparação no fuso de Porto Alegre)."""
        cutoff = quote(now.astimezone(LOCAL_TZ).isoformat(timespec="seconds"), safe="")
        url = f"{self.base}?tipo=eq.evento&ativo=eq.true&agenda_evento->>fim=lt.{cutoff}"
        self._send("PATCH", url, {"ativo": False}, "return=minimal")


def run(input_path: Path, *, dry_run: bool = False, now: datetime | None = None, writer: SupabaseWriter | None = None) -> dict:
    now = now or datetime.now(timezone.utc)
    rows = json.loads(Path(input_path).read_text(encoding="utf-8"))
    if not isinstance(rows, list):
        raise ValueError("o arquivo de entrada deve conter uma lista de lugares")
    prepared = prepare_rows(rows, now)
    summary = {
        "total": len(prepared),
        "ativos": sum(1 for row in prepared if row["ativo"]),
        "eventos_vencidos": sum(1 for row in prepared if row["tipo"] == "evento" and not row["ativo"]),
    }
    if dry_run:
        return summary
    if writer is None:
        url = os.environ.get("SUPABASE_URL", "").strip()
        key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
        if not url or not key:
            raise RuntimeError("defina SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY")
        writer = SupabaseWriter(url, key, os.environ.get("SUPABASE_TABLE", DEFAULT_TABLE))
    writer.upsert(prepared)
    writer.deactivate_expired_events(now)
    return summary


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--input", type=Path, default=DEFAULT_INPUT, help="JSON limpo do T1")
    parser.add_argument("--dry-run", action="store_true", help="só conta o que seria enviado")
    args = parser.parse_args(argv)

    try:
        summary = run(args.input, dry_run=args.dry_run)
    except (OSError, ValueError, RuntimeError) as error:
        print(f"Erro no upsert: {error}", file=sys.stderr)
        return 1
    action = "Seriam enviados" if args.dry_run else "Enviados"
    print(
        f"{action} {summary['total']} lugares ({summary['ativos']} ativos, "
        f"{summary['eventos_vencidos']} eventos vencidos inativados)."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
