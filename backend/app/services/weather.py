"""Consulta da previsão do tempo em tempo real (Open-Meteo, sem chave)."""

from datetime import date

import httpx

from app.config import settings

OPEN_METEO_URL = "https://api.open-meteo.com/v1/forecast"
TIMEOUT_SECONDS = 5.0

# Probabilidade máxima de chuva no dia (%) a partir da qual lugares abertos saem do roteiro.
RAIN_PROBABILITY_THRESHOLD = 50

# Códigos WMO de chuva, neve e tempestade, usados só quando não há probabilidade.
BAD_WEATHER_CODES = (
    set(range(51, 68)) | set(range(71, 78)) | set(range(80, 87)) | set(range(95, 100))
)
# Tempestade conta sempre, independentemente da probabilidade.
STORM_CODES = set(range(95, 100))


class WeatherUnavailableError(Exception):
    """A previsão não pôde ser obtida; quem chama decide o fallback."""


async def fetch_forecast(
    latitude: float,
    longitude: float,
    day: date,
    *,
    client: httpx.AsyncClient | None = None,
) -> dict:
    params = {
        "latitude": latitude,
        "longitude": longitude,
        "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max",
        "timezone": "America/Sao_Paulo",
        "start_date": day.isoformat(),
        "end_date": day.isoformat(),
    }
    url = settings.weather_api_url or OPEN_METEO_URL

    try:
        if client is None:
            async with httpx.AsyncClient(timeout=TIMEOUT_SECONDS) as own_client:
                response = await own_client.get(url, params=params)
        else:
            response = await client.get(url, params=params, timeout=TIMEOUT_SECONDS)
        response.raise_for_status()
        daily = response.json()["daily"]
        return {
            "date": day.isoformat(),
            "weather_code": daily["weather_code"][0],
            "temperature_max": daily["temperature_2m_max"][0],
            "temperature_min": daily["temperature_2m_min"][0],
            "precipitation_probability_max": daily["precipitation_probability_max"][0],
        }
    except (httpx.HTTPError, KeyError, IndexError, TypeError, ValueError) as error:
        raise WeatherUnavailableError("previsão do tempo indisponível") from error


def is_bad_weather(forecast: dict) -> bool:
    code = forecast.get("weather_code")
    if code in STORM_CODES:
        return True
    probability = forecast.get("precipitation_probability_max")
    if isinstance(probability, (int, float)):
        return probability >= RAIN_PROBABILITY_THRESHOLD
    return code in BAD_WEATHER_CODES
