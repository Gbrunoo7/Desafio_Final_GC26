from datetime import date

import httpx
import pytest

from app.services.weather import WeatherUnavailableError, fetch_forecast, is_bad_weather

DAY = date(2026, 11, 23)


async def test_fetch_forecast_parses_daily_values():
    def handler(request):
        assert request.url.params["start_date"] == "2026-11-23"
        return httpx.Response(
            200,
            json={
                "daily": {
                    "weather_code": [61],
                    "temperature_2m_max": [24.0],
                    "temperature_2m_min": [16.0],
                    "precipitation_probability_max": [80],
                }
            },
        )

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as client:
        forecast = await fetch_forecast(-30.03, -51.22, DAY, client=client)

    assert forecast["weather_code"] == 61
    assert is_bad_weather(forecast)


async def test_fetch_forecast_raises_controlled_error_on_failure():
    async with httpx.AsyncClient(
        transport=httpx.MockTransport(lambda request: httpx.Response(500))
    ) as client:
        with pytest.raises(WeatherUnavailableError):
            await fetch_forecast(-30.03, -51.22, DAY, client=client)


def test_clear_sky_is_not_bad_weather():
    assert not is_bad_weather({"weather_code": 0})


def test_bad_weather_uses_rain_probability_when_available():
    assert not is_bad_weather({"weather_code": 51, "precipitation_probability_max": 24})
    assert is_bad_weather({"weather_code": 3, "precipitation_probability_max": 50})


def test_storm_is_always_bad_weather():
    assert is_bad_weather({"weather_code": 95, "precipitation_probability_max": 10})
