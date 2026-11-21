import io
import json
from urllib.parse import parse_qs, urlparse
from unittest.mock import patch

from t2.collect_mapa_cultura import collect_city, fetch_all


def mock_response(payload):
    return io.BytesIO(json.dumps(payload).encode("utf-8"))


def test_fetch_all_follows_pages_until_last_partial_page():
    requested_pages = []

    def fake_urlopen(request, timeout):
        params = parse_qs(urlparse(request.full_url).query)
        requested_pages.append(params["@page"][0])
        page = int(params["@page"][0])
        return mock_response([{"id": page * 2 - 1}, {"id": page * 2}] if page == 1 else [{"id": 3}])

    with patch("t2.collect_mapa_cultura.urlopen", side_effect=fake_urlopen):
        result = fetch_all("space/find", {}, page_size=2)

    assert [record["id"] for record in result] == [1, 2, 3]
    assert requested_pages == ["1", "2"]


def test_collect_city_preserves_api_records_and_fetches_linked_events():
    source_space = {"id": 10, "name": "Espaço", "acessibilidade_fisica": ["Rampa"]}
    source_occurrence = {
        "id": 20,
        "eventId": 30,
        "spaceId": 10,
        "startsOn": {"date": "2026-12-01"},
    }
    source_event = {"id": 30, "name": "Evento", "shortDescription": "Original"}
    requested = []

    def fake_urlopen(request, timeout):
        parsed_url = urlparse(request.full_url)
        params = parse_qs(parsed_url.query)
        requested.append((parsed_url.path, params))

        if parsed_url.path.endswith("/space/find"):
            return mock_response([source_space])
        if parsed_url.path.endswith("/eventOccurrence/find"):
            return mock_response([source_occurrence])
        if parsed_url.path.endswith("/event/find"):
            return mock_response([source_event])
        raise AssertionError(f"Endpoint inesperado: {parsed_url.path}")

    with patch("t2.collect_mapa_cultura.urlopen", side_effect=fake_urlopen):
        result = collect_city(page_size=100)

    assert result["spaces"] == [source_space]
    assert result["event_occurrences"] == [source_occurrence]
    assert result["events"] == [source_event]
    assert requested[0][1]["En_Municipio"] == ["EQ(Porto Alegre)"]
    assert requested[0][1]["En_Estado"] == ["EQ(RS)"]
    assert requested[1][1]["spaceId"] == ["IN(10)"]
    assert requested[2][1]["id"] == ["IN(30)"]
