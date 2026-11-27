from uuid import uuid4

from fastapi import FastAPI, HTTPException, status

from app.schemas import (
    ItineraryRequest,
    ItineraryResponse,
    ReplaceStopRequest,
    ReplaceStopResponse,
)
from app.services.itinerary import replace_stop

app = FastAPI(title="Roteiros Culturais — T3", version="0.2.0")


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/itineraries", response_model=ItineraryResponse)
def create_itinerary(request: ItineraryRequest):
    # O endpoint será conectado às integrações depois que o T2 publicar os dados normalizados.
    return {
        "itinerary_id": str(uuid4()),
        "weather": {},
        "stops": [],
        "estimated_cost": 0.0,
        "estimated_minutes": 0,
    }


@app.post("/itineraries/stops/replace", response_model=ReplaceStopResponse)
def replace_itinerary_stop(request: ReplaceStopRequest):
    try:
        replacement = replace_stop(request)
    except LookupError as error:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=str(error),
        ) from error

    updated_stops = list(request.current_stops)
    updated_stops[request.stop_index] = replacement

    return {
        "itinerary_id": str(uuid4()),
        "stops": updated_stops,
        "replaced_index": request.stop_index,
    }


@app.post(
    "/itineraries/{itinerary_id}/stops/{stop_index}/replace",
    response_model=ReplaceStopResponse,
)
def replace_legacy_itinerary_stop(
    itinerary_id: str,
    stop_index: int,
    request: ReplaceStopRequest,
):
    if stop_index != request.stop_index:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="stop_index da URL difere de stop_index da requisição",
        )

    try:
        replacement = replace_stop(request)
    except LookupError as error:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=str(error),
        ) from error

    updated_stops = list(request.current_stops)
    updated_stops[stop_index] = replacement

    return {
        "itinerary_id": itinerary_id,
        "stops": updated_stops,
        "replaced_index": stop_index,
    }
