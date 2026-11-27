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
