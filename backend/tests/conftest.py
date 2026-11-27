import json
from pathlib import Path

import pytest

from app.config import REPO_ROOT
from app.main import app, get_llm, get_places_loader, get_weather_fetcher
from app.schemas import Place

EXAMPLE_PATH: Path = REPO_ROOT / "data" / "lugares_exemplo.json"
CLEAR_SKY = {
    "date": "2026-11-28",
    "weather_code": 0,
    "temperature_max": 27.0,
    "temperature_min": 17.0,
    "precipitation_probability_max": 5,
}


def example_places() -> list[Place]:
    return [Place.model_validate(row) for row in json.loads(EXAMPLE_PATH.read_text("utf-8"))]


class FakeBackends:
    """Estado mutável que cada teste pode ajustar."""

    def __init__(self):
        self.places = [place for place in example_places() if place.ativo]
        self.forecast: dict | Exception = dict(CLEAR_SKY)
        self.llm = None

    async def load_places(self):
        if isinstance(self.places, Exception):
            raise self.places
        return self.places

    async def fetch_weather(self, latitude, longitude, day):
        if isinstance(self.forecast, Exception):
            raise self.forecast
        return self.forecast


@pytest.fixture(autouse=True)
def backends():
    fake = FakeBackends()
    app.dependency_overrides[get_places_loader] = lambda: fake.load_places
    app.dependency_overrides[get_weather_fetcher] = lambda: fake.fetch_weather
    app.dependency_overrides[get_llm] = lambda: fake.llm
    yield fake
    app.dependency_overrides.clear()
