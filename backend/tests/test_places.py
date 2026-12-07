import httpx
import pytest

from app.config import settings
from app.errors import DataSourceError
from app.services import supabase
from app.services.places import load_local_rows, parse_places
from tests.conftest import EXAMPLE_PATH
from tests.helpers import place_payload


def test_example_dataset_follows_contract():
    rows = load_local_rows(EXAMPLE_PATH)
    assert len(parse_places(rows)) == len(rows)


def test_invalid_rows_are_discarded_not_fatal():
    broken = place_payload("broken", "Sem coordenada")
    broken["latitude"] = None
    places = parse_places([place_payload("ok", "Ok"), broken])
    assert [p.id_origem for p in places] == ["ok"]


def test_missing_local_file_raises_data_source_error(tmp_path):
    with pytest.raises(DataSourceError):
        load_local_rows(tmp_path / "nao_existe.json")


@pytest.fixture
def supabase_settings(monkeypatch):
    monkeypatch.setattr(settings, "supabase_url", "https://exemplo.supabase.co")
    monkeypatch.setattr(settings, "supabase_anon_key", "anon")


async def test_supabase_reads_active_rows_with_pagination(supabase_settings, monkeypatch):
    monkeypatch.setattr(supabase, "PAGE_SIZE", 2)
    offsets = []

    def handler(request):
        assert request.url.path == "/rest/v1/lugares"
        assert request.url.params["ativo"] == "eq.true"
        assert request.headers["apikey"] == "anon"
        offset = int(request.url.params["offset"])
        offsets.append(offset)
        rows = [{"n": 1}, {"n": 2}] if offset == 0 else [{"n": 3}]
        return httpx.Response(200, json=rows)

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        rows = await supabase.fetch_active_rows(client=client)

    assert [row["n"] for row in rows] == [1, 2, 3]
    assert offsets == [0, 2]


async def test_supabase_error_becomes_data_source_error(supabase_settings):
    transport = httpx.MockTransport(lambda request: httpx.Response(500))
    async with httpx.AsyncClient(transport=transport) as client:
        with pytest.raises(DataSourceError):
            await supabase.fetch_active_rows(client=client)


async def test_supabase_not_configured(monkeypatch):
    monkeypatch.setattr(settings, "supabase_url", "")
    with pytest.raises(DataSourceError):
        await supabase.fetch_active_rows()


async def test_supabase_timeout_becomes_data_source_error(supabase_settings):
    def handler(request):
        raise httpx.ReadTimeout("demorou", request=request)

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        with pytest.raises(DataSourceError):
            await supabase.fetch_active_rows(client=client)


@pytest.mark.parametrize(
    "url",
    ["http://exemplo.supabase.co", "ftp://exemplo.supabase.co", "exemplo.supabase.co"],
)
async def test_supabase_rejects_insecure_url(monkeypatch, url):
    monkeypatch.setattr(settings, "supabase_url", url)
    monkeypatch.setattr(settings, "supabase_anon_key", "anon")

    with pytest.raises(DataSourceError, match="https"):
        await supabase.fetch_active_rows()


@pytest.mark.parametrize(
    "url", ["https://exemplo.supabase.co/", "http://127.0.0.1:54321", "http://localhost:54321"]
)
def test_supabase_accepts_https_and_local_dev(url):
    assert supabase.validate_supabase_url(url) == url.rstrip("/")


# ---------------------------------------------------------------- inativos não viram candidatos


def expired_event_row() -> dict:
    """Evento que ainda estaria na data, mas foi marcado como inativo pelo pipeline."""
    row = place_payload("evento_expirado", "Evento expirado", "show")
    row.update(
        tipo="evento",
        ativo=False,
        agenda_evento={"inicio": "2026-11-01", "fim": "2026-12-31"},
    )
    return row


async def test_inactive_rows_from_supabase_are_dropped(monkeypatch):
    from app.services import places

    async def fake_fetch():
        # Simula o banco devolvendo um inativo (ex.: RLS desligada por engano).
        return [place_payload("ativo", "Ativo"), expired_event_row()]

    monkeypatch.setattr(settings, "data_source", "supabase")
    monkeypatch.setattr(places, "fetch_active_rows", fake_fetch)

    result = await places.load_active_places()

    assert [p.id_origem for p in result] == ["ativo"]


async def test_inactive_rows_from_local_file_are_dropped(monkeypatch, tmp_path):
    import json

    from app.services import places

    data = tmp_path / "lugares.json"
    data.write_text(json.dumps([place_payload("ativo", "Ativo"), expired_event_row()]))
    monkeypatch.setattr(settings, "data_source", "local")
    monkeypatch.setattr(settings, "local_data_path", data)

    result = await places.load_active_places()

    assert [p.id_origem for p in result] == ["ativo"]


def test_inactive_event_never_reaches_the_itinerary(monkeypatch, tmp_path):
    """Ponta a ponta, com o carregador real (sem o filtro da preparação de teste)."""
    import json

    from fastapi.testclient import TestClient

    from app.main import app, get_places_loader
    from app.services.places import load_active_places
    from tests.helpers import request_payload

    data = tmp_path / "lugares.json"
    data.write_text(json.dumps([place_payload("ativo", "Ativo"), expired_event_row()]))
    monkeypatch.setattr(settings, "data_source", "local")
    monkeypatch.setattr(settings, "local_data_path", data)
    app.dependency_overrides[get_places_loader] = lambda: load_active_places

    body = TestClient(app).post("/itineraries", json=request_payload()).json()

    ids = [p["id_origem"] for s in body["stops"] for p in [s["place"], *s["same_venue"]]]
    assert ids == ["ativo"]


def test_supabase_auth_headers_support_legacy_and_new_keys():
    from app.services.supabase import auth_headers

    assert auth_headers("eyJhbGciOi") == {"apikey": "eyJhbGciOi", "Authorization": "Bearer eyJhbGciOi"}
    assert auth_headers("sb_publishable_xyz") == {"apikey": "sb_publishable_xyz"}
