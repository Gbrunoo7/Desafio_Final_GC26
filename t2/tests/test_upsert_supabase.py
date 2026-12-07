import io
import json
from datetime import datetime, timezone
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import unquote

import pytest

from t2.upsert_supabase import COLUMNS, SupabaseWriter, event_expired, main, prepare_rows, run

NOW = datetime(2026, 12, 7, 15, 0, tzinfo=timezone.utc)


def place(ident="1", **overrides):
    row = {
        "fonte": "mapa_cultura", "id_origem": ident, "tipo": "local_fixo", "nome": "Museu",
        "categoria": "museu", "endereco": "Rua A", "latitude": -30.03, "longitude": -51.22,
        "ativo": True, "atualizado_em": "2026-12-01T00:00:00+00:00", "ambiente": "fechado",
        "custo_tipo": "gratis", "duracao_media_min": 60, "agenda_evento": None,
        "horario_funcionamento": {"status": "nao_informado", "dias": None},
        "acessibilidade": {"selo": "confirmada", "tem_rampa": "sim", "outros_itens": []},
        "valor_estimado": 0.0, "descricao": None, "link_origem": None, "tags_extras": [],
    }
    row.update(overrides)
    return row


def event(ident, inicio, fim=None):
    return place(ident, tipo="evento", agenda_evento={"inicio": inicio, "fim": fim})


def test_prepare_rows_keeps_contract_columns_and_stamps_sync_time():
    rows = prepare_rows([place(_erros_validacao=["x"], extra="y")], NOW)
    assert set(rows[0]) == set(COLUMNS)
    assert rows[0]["atualizado_em"] == NOW.isoformat()


@pytest.mark.parametrize(
    ("row", "expired"),
    [
        (event("e1", "2026-12-01T18:00:00-03:00", "2026-12-01T20:00:00-03:00"), True),
        (event("e2", "2026-12-10T18:00:00-03:00", "2026-12-10T20:00:00-03:00"), False),
        (event("e3", "2026-12-01T18:00:00-03:00"), True),  # sem fim: vale o início
        # 13:00 em Porto Alegre = 16:00 UTC, ainda depois de NOW (15:00 UTC): o fuso conta.
        (event("e4", "2026-12-07T13:00:00-03:00"), False),
        (place("p1"), False),
    ],
)
def test_event_expired(row, expired):
    assert event_expired(row, NOW) is expired


def test_expired_events_are_sent_inactive():
    rows = prepare_rows([event("e1", "2026-12-01T18:00:00-03:00"), place("p1")], NOW)
    assert [row["ativo"] for row in rows] == [False, True]


class Recorder:
    def __init__(self):
        self.requests = []

    def __call__(self, request, timeout):
        self.requests.append(request)
        return io.BytesIO(b"")


def test_upsert_sends_batches_with_merge_and_then_deactivates(tmp_path):
    data = tmp_path / "lugares.json"
    data.write_text(json.dumps([place(str(i)) for i in range(3)]), encoding="utf-8")
    recorder = Recorder()
    writer = SupabaseWriter("https://proj.supabase.co", "eyJservice-key")

    with patch("t2.upsert_supabase.urlopen", recorder), patch("t2.upsert_supabase.BATCH_SIZE", 2):
        summary = run(data, now=NOW, writer=writer)

    assert summary == {"total": 3, "ativos": 3, "eventos_vencidos": 0}
    posts = [r for r in recorder.requests if r.get_method() == "POST"]
    patches = [r for r in recorder.requests if r.get_method() == "PATCH"]
    assert [len(json.loads(r.data)) for r in posts] == [2, 1]
    assert posts[0].full_url == "https://proj.supabase.co/rest/v1/lugares?on_conflict=fonte,id_origem"
    assert "resolution=merge-duplicates" in posts[0].get_header("Prefer")
    assert posts[0].get_header("Authorization") == "Bearer eyJservice-key"
    assert "service-key" not in posts[0].full_url
    assert len(patches) == 1
    url = unquote(patches[0].full_url)
    assert "tipo=eq.evento&ativo=eq.true&agenda_evento->>fim=lt.2026-12-07T12:00:00-03:00" in url
    assert json.loads(patches[0].data) == {"ativo": False}


def test_http_error_reports_postgrest_detail():
    def fail(request, timeout):
        raise HTTPError(request.full_url, 400, "Bad Request", {}, io.BytesIO(b'{"message":"violates check"}'))

    writer = SupabaseWriter("https://proj.supabase.co", "service-key")
    with patch("t2.upsert_supabase.urlopen", fail), pytest.raises(RuntimeError, match="violates check"):
        writer.upsert([place()])


def test_rejects_plain_http_url():
    with pytest.raises(ValueError):
        SupabaseWriter("http://proj.supabase.co", "k")


def test_dry_run_needs_no_credentials(tmp_path, capsys, monkeypatch):
    monkeypatch.delenv("SUPABASE_URL", raising=False)
    data = tmp_path / "lugares.json"
    data.write_text(json.dumps([place()]), encoding="utf-8")
    assert main(["--input", str(data), "--dry-run"]) == 0
    assert "Seriam enviados 1 lugares" in capsys.readouterr().out


def test_missing_credentials_fail(tmp_path, monkeypatch):
    monkeypatch.delenv("SUPABASE_URL", raising=False)
    monkeypatch.delenv("SUPABASE_SERVICE_ROLE_KEY", raising=False)
    data = tmp_path / "lugares.json"
    data.write_text(json.dumps([place()]), encoding="utf-8")
    assert main(["--input", str(data)]) == 1


def test_new_secret_key_goes_only_in_apikey_header():
    writer = SupabaseWriter("https://proj.supabase.co", "sb_secret_abc")
    assert writer.headers["apikey"] == "sb_secret_abc"
    assert "Authorization" not in writer.headers
