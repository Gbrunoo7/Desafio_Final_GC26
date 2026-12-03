import io
import json
from datetime import date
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
        result = collect_city(
            page_size=100,
            reference_date=date(2026, 12, 1),
        )

    assert result["spaces"] == [source_space]
    assert result["event_occurrences"] == [source_occurrence]
    assert result["events"] == [source_event]
    assert requested[0][1]["En_Municipio"] == ["EQ(Porto Alegre)"]
    assert requested[0][1]["En_Estado"] == ["EQ(RS)"]
    assert requested[1][1]["spaceId"] == ["IN(10)"]
    assert requested[2][1]["id"] == ["IN(30)"]


def test_collect_city_keeps_only_current_or_future_occurrences():
    occurrences = [
        {
            "id": 1,
            "eventId": 101,
            "startsOn": {"date": "2026-12-01 00:00:00"},
            "frequency": "once",
        },
        {
            "id": 2,
            "eventId": 102,
            "startsOn": {"date": "2026-12-02 00:00:00"},
            "frequency": "once",
        },
        {
            "id": 3,
            "eventId": 103,
            "startsOn": {"date": "2026-02-21 00:00:00"},
            "frequency": "weekly",
            "until": {"date": "2026-12-05 00:00:00"},
        },
        {
            "id": 4,
            "eventId": 104,
            "startsOn": {"date": "2026-02-21 00:00:00"},
            "frequency": "weekly",
            "until": {"date": "2026-11-30 00:00:00"},
        },
        {
            "id": 5,
            "eventId": 105,
            "startsOn": {"date": "2026-12-01 00:00:00"},
            "endsAt": {"date": "2026-12-02 18:00:00"},
            "frequency": "once",
        },
    ]
    events = [{"id": event_id} for event_id in (101, 102, 103, 104, 105)]
    requested_event_ids = []

    def fake_urlopen(request, timeout):
        parsed_url = urlparse(request.full_url)
        params = parse_qs(parsed_url.query)

        if parsed_url.path.endswith("/space/find"):
            return mock_response([{"id": 10}])
        if parsed_url.path.endswith("/eventOccurrence/find"):
            return mock_response(occurrences)
        if parsed_url.path.endswith("/event/find"):
            requested_id_list = params["id"][0][3:-1].split(",")
            requested_event_ids.extend(requested_id_list)
            return mock_response(
                [event for event in events if str(event["id"]) in requested_id_list]
            )
        raise AssertionError(f"Endpoint inesperado: {parsed_url.path}")

    with patch("t2.collect_mapa_cultura.urlopen", side_effect=fake_urlopen):
        result = collect_city(reference_date=date(2026, 12, 2))

    assert [item["id"] for item in result["event_occurrences"]] == [2, 3, 5]
    assert requested_event_ids == ["102", "103", "105"]
    assert result["events"] == [{"id": 102}, {"id": 103}, {"id": 105}]
