import logging

from fastapi import Depends, FastAPI, HTTPException, Request, status
from fastapi.responses import JSONResponse

from app.errors import DataSourceError
from app.schemas import (
    ItineraryRequest,
    ItineraryResponse,
    ReplaceStopRequest,
    ReplaceStopResponse,
)
from app.services.ai import LLMClient, get_llm_client
from app.services.places import load_active_places
from app.services.planner import (
    PlacesLoader,
    WeatherFetcher,
    create_itinerary,
    replace_itinerary_stop,
)
from app.services.weather import fetch_forecast

logger = logging.getLogger(__name__)

app = FastAPI(title="Itinerários Personalizados — T3", version="0.3.0")


# Dependências substituíveis nos testes (app.dependency_overrides).
def get_places_loader() -> PlacesLoader:
    return load_active_places


def get_weather_fetcher() -> WeatherFetcher:
    return fetch_forecast


def get_llm() -> LLMClient | None:
    return get_llm_client()


@app.exception_handler(DataSourceError)
async def data_source_error(_: Request, error: DataSourceError):
    logger.error("fonte de dados indisponível: %s", error)
    return JSONResponse(
        status_code=status.HTTP_502_BAD_GATEWAY,
        content={"detail": "fonte de dados indisponível"},
    )


@app.exception_handler(Exception)
async def unexpected_error(_: Request, error: Exception):
    logger.exception("erro interno", exc_info=error)
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={"detail": "erro interno"},
    )


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/itineraries", response_model=ItineraryResponse)
async def create_itinerary_route(
    request: ItineraryRequest,
    load_places: PlacesLoader = Depends(get_places_loader),
    fetch_weather: WeatherFetcher = Depends(get_weather_fetcher),
    llm: LLMClient | None = Depends(get_llm),
):
    try:
        return await create_itinerary(
            request, load_places=load_places, fetch_weather=fetch_weather, llm=llm
        )
    except LookupError as error:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(error)) from error


async def _replace(request, itinerary_id, load_places, fetch_weather):
    try:
        return await replace_itinerary_stop(
            request,
            itinerary_id=itinerary_id,
            load_places=load_places,
            fetch_weather=fetch_weather,
        )
    except LookupError as error:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail=str(error)) from error


@app.post("/itineraries/stops/replace", response_model=ReplaceStopResponse)
async def replace_stop_route(
    request: ReplaceStopRequest,
    load_places: PlacesLoader = Depends(get_places_loader),
    fetch_weather: WeatherFetcher = Depends(get_weather_fetcher),
):
    return await _replace(request, None, load_places, fetch_weather)


@app.post(
    "/itineraries/{itinerary_id}/stops/{stop_index}/replace",
    response_model=ReplaceStopResponse,
)
async def replace_stop_legacy_route(
    itinerary_id: str,
    stop_index: int,
    request: ReplaceStopRequest,
    load_places: PlacesLoader = Depends(get_places_loader),
    fetch_weather: WeatherFetcher = Depends(get_weather_fetcher),
):
    if stop_index != request.stop_index:
        raise HTTPException(
            status_code=422,
            detail="stop_index da URL difere de stop_index da requisição",
        )
    return await _replace(request, itinerary_id, load_places, fetch_weather)
