import io
import json
from urllib.error import HTTPError
from urllib.parse import parse_qs
from unittest.mock import patch

from t2.collect_overpass import (
    OVERPASS_MIRRORS,
    OVERPASS_SERVER_TIMEOUT_SECONDS,
    PORTO_ALEGRE_BBOX,
    REQUEST_TIMEOUT_SECONDS,
    build_overpass_query,
    collect_city,
    fetch_overpass,
)


def mock_response(payload):
    return io.BytesIO(json.dumps(payload).encode("utf-8"))


def test_query_is_restricted_to_porto_alegre_bbox_and_target_tags():
    query = build_overpass_query(bbox=PORTO_ALEGRE_BBOX)

    assert "(-30.2576,-51.3,-29.905,-51.01)" in query
    assert 'nwr["amenity"="restaurant"]' in query
    assert 'nwr["amenity"="cafe"]' in query
    assert 'nwr["amenity"="fast_food"]' in query
    assert 'nwr["amenity"="food_court"]' in query
    assert 'nwr["amenity"="bar"]' in query
    assert 'nwr["amenity"="pub"]' in query
    assert 'nwr["amenity"="ice_cream"]' in query
    assert 'nwr["amenity"="cinema"]' in query
    assert 'nwr["amenity"="arts_centre"]' in query
    assert 'nwr["amenity"="bbq"]' in query
    assert 'nwr["amenity"="marketplace"]' in query
    assert 'nwr["leisure"="park"]' in query


def test_collect_city_preserves_raw_elements_and_metadata():
    payload = {
        "elements": [
            {
                "type": "node",
                "id": 123,
                "lat": -30.03,
                "lon": -51.20,
                "tags": {"amenity": "cafe", "name": "Café teste"},
            }
        ]
    }

    def fake_urlopen(request, timeout):
        assert timeout == REQUEST_TIMEOUT_SECONDS
        form = parse_qs(request.data.decode("utf-8"))
        query = form["data"][0]
        # Limite oficial do município, não o bbox (que pega parte de Canoas).
        assert '["name"="Porto Alegre"]["admin_level"="8"]' in query
        assert 'nwr["amenity"="cafe"](area.city);' in query
        assert "-29.905" not in query
        return mock_response(payload)

    with patch("t2.collect_overpass.urlopen", side_effect=fake_urlopen):
        result = collect_city()

    assert result["elements"] == payload["elements"]
    assert result["metadata"]["fonte"] == "openstreetmap"
    assert result["metadata"]["recorte"] == "municipio"
    assert result["metadata"]["bounding_box"] == list(PORTO_ALEGRE_BBOX)


def test_explicit_bbox_query_uses_bbox():
    def fake_urlopen(request, timeout):
        assert "-30.2576,-51.3,-29.905,-51.01" in parse_qs(request.data.decode("utf-8"))["data"][0]
        return mock_response({"elements": []})

    with patch("t2.collect_overpass.urlopen", side_effect=fake_urlopen):
        result = collect_city(bbox_query=True)

    assert result["metadata"]["recorte"] == "bbox"


def test_fetch_overpass_retries_and_eventually_succeeds():
    calls = []

    def flaky_urlopen(request, timeout):
        calls.append(request.full_url)
        if len(calls) == 1:
            raise TimeoutError("temporariamente indisponível")
        return mock_response({"elements": []})

    with patch("t2.collect_overpass.urlopen", side_effect=flaky_urlopen), patch(
        "t2.collect_overpass.time.sleep", return_value=None
    ):
        result = fetch_overpass("[out:json];node(1);out;", max_retries=2)

    assert result == {"elements": []}
    assert len(calls) == 2


def test_fetch_overpass_respects_rate_limit_retry_after():
    calls = []

    def rate_limited_once(request, timeout):
        calls.append(request.full_url)
        if len(calls) == 1:
            raise HTTPError(request.full_url, 429, "Too Many Requests", {"Retry-After": "7"}, None)
        return mock_response({"elements": []})

    with patch("t2.collect_overpass.urlopen", side_effect=rate_limited_once), patch(
        "t2.collect_overpass.time.sleep"
    ) as sleep:
        result = fetch_overpass("[out:json];node(1);out;", max_retries=2)

    assert result == {"elements": []}
    assert sleep.call_args_list == [((7.0,),)]


def test_fetch_overpass_rejects_invalid_payload():
    with patch("t2.collect_overpass.urlopen", return_value=mock_response({"nodes": []})):
        try:
            fetch_overpass("[out:json];node(1);out;", max_retries=1)
        except RuntimeError as error:
            assert "elements" in str(error)
        else:
            raise AssertionError("Era esperado RuntimeError")


def test_collect_city_uses_nominatim_when_overpass_fails():
    fallback_elements = [{"type": "node", "id": 999, "lat": -30.03, "lon": -51.20, "tags": {"amenity": "cafe"}}]

    with patch("t2.collect_overpass.fetch_overpass", side_effect=RuntimeError("Overpass indisponível")), patch(
        "t2.collect_overpass.fetch_nominatim_fallback",
        return_value=(fallback_elements, "nominatim"),
    ) as fallback:
        result = collect_city()

    assert result["elements"] == fallback_elements
    assert result["metadata"]["fonte_coleta"] == "nominatim"
    assert result["metadata"]["fallback_nominatim"] is True
    fallback.assert_called_once()


def test_nominatim_fallback_keeps_real_osm_tags_and_drops_parking():
    from t2.collect_overpass import fetch_nominatim_fallback

    records = [
        {"osm_type": "way", "osm_id": 1, "lat": "-30.02", "lon": "-51.19", "category": "leisure",
         "type": "park", "name": "Parque Moinhos de Vento", "display_name": "Parque, Porto Alegre",
         "extratags": {"tourism": "attraction"}},
        {"osm_type": "way", "osm_id": 2, "lat": "-30.02", "lon": "-51.19", "category": "amenity",
         "type": "parking", "name": "Estacionamento Tchê Park", "display_name": "Estacionamento"},
        {"osm_type": "node", "osm_id": 3, "lat": "-30.03", "lon": "-51.21", "category": "shop",
         "type": "coffee", "name": "Loja de café", "display_name": "Loja"},
        {"osm_type": "node", "osm_id": 4, "lat": "-30.03", "lon": "-51.21", "category": "amenity",
         "type": "cafe", "name": "Café", "display_name": "Café, Porto Alegre"},
    ]

    def fake_urlopen(request, timeout):
        assert "limit=40" in request.full_url
        return mock_response(records)

    with patch("t2.collect_overpass.urlopen", side_effect=fake_urlopen), patch(
        "t2.collect_overpass.time.sleep"
    ):
        elements, source = fetch_nominatim_fallback(bbox=PORTO_ALEGRE_BBOX, city="Porto Alegre")

    assert source == "nominatim"
    by_id = {element["id"]: element for element in elements}
    assert set(by_id) == {1, 4}
    assert by_id[1]["tags"] == {"tourism": "attraction", "name": "Parque Moinhos de Vento", "leisure": "park"}
    assert by_id[4]["tags"]["amenity"] == "cafe"
    assert "leisure" not in by_id[4]["tags"]


def test_server_timeout_fits_inside_client_timeout():
    query = build_overpass_query(bbox=PORTO_ALEGRE_BBOX)
    assert f"[timeout:{OVERPASS_SERVER_TIMEOUT_SECONDS}]" in query
    assert OVERPASS_SERVER_TIMEOUT_SECONDS < REQUEST_TIMEOUT_SECONDS


def test_collect_city_tries_next_mirror_before_success():
    tried = []

    def fake_fetch(query, *, api_url, timeout, max_retries):
        tried.append(api_url)
        if api_url == OVERPASS_MIRRORS[0]:
            raise RuntimeError("HTTP Error 504")
        return {"elements": [{"type": "node", "id": 1}]}

    with patch("t2.collect_overpass.fetch_overpass", side_effect=fake_fetch):
        result = collect_city()

    assert tried == list(OVERPASS_MIRRORS[:2])
    assert result["metadata"]["api_url"] == OVERPASS_MIRRORS[1]
    assert result["metadata"]["fonte_coleta"] == "overpass"
    assert result["metadata"]["fallback_nominatim"] is False


def test_explicit_api_url_skips_mirrors():
    tried = []

    def fake_fetch(query, *, api_url, timeout, max_retries):
        tried.append(api_url)
        return {"elements": []}

    with patch("t2.collect_overpass.fetch_overpass", side_effect=fake_fetch):
        collect_city(api_url="https://meu.overpass/api/interpreter")

    assert tried == ["https://meu.overpass/api/interpreter"]
