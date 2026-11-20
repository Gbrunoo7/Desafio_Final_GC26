from fastapi import FastAPI

from app.schemas import ItineraryRequest

app = FastAPI(title="Roteiros Culturais — T3", version="0.1.0")


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/itineraries")
def create_itinerary(request: ItineraryRequest):
    # Implementado após validar o contrato de dados fornecido pelo T2.
    return {
        "itinerary_id": None,
        "weather": {},
        "stops": [],
        "estimated_cost": 0.0,
        "estimated_minutes": 0,
    }
