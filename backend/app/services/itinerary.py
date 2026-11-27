"""Filtros rígidos e cálculos de custo e tempo."""

from datetime import date
from math import asin, cos, radians, sin, sqrt

from app.schemas import (
    AccessibilitySeal,
    CostType,
    Environment,
    ItineraryRequest,
    Place,
    RampStatus,
    ReplaceStopRequest,
    ScheduleStatus,
)

WEEKDAY_KEYS = ("seg", "ter", "qua", "qui", "sex", "sab", "dom")


def distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Distância em linha reta (Haversine)."""
    lat1, lon1, lat2, lon2 = map(radians, (lat1, lon1, lat2, lon2))
    a = sin((lat2 - lat1) / 2) ** 2 + cos(lat1) * cos(lat2) * sin((lon2 - lon1) / 2) ** 2
    return 2 * 6371.0 * asin(sqrt(a))


def is_open_on(place: Place, day: date) -> bool:
    """Só considera fechado quando o horário estruturado diz isso; não inventa fechamento."""
    schedule = place.horario_funcionamento
    if schedule.status != ScheduleStatus.estruturado or not schedule.dias:
        return True
    key = WEEKDAY_KEYS[day.weekday()]
    if key not in schedule.dias:
        return True
    return schedule.dias[key] is not None


def is_accessible(place: Place) -> bool:
    if place.acessibilidade.tem_rampa == RampStatus.nao:
        return False
    return place.acessibilidade.selo != AccessibilitySeal.nao_informada


def fits_budget(place: Place, remaining_budget: float) -> bool:
    if place.valor_estimado is not None:
        return place.valor_estimado <= remaining_budget
    # Pago sem valor conhecido só é aceito se ainda houver algum orçamento.
    if place.custo_tipo == CostType.pago:
        return remaining_budget > 0
    return True


def matches_preferences(place: Place, preferences: list[str]) -> bool:
    if not preferences:
        return True
    searchable = " ".join([place.categoria] + place.tags_extras).lower()
    return any(preference.lower() in searchable for preference in preferences)


def is_eligible(
    place: Place,
    request: ItineraryRequest,
    *,
    excluded_ids: set[str],
    remaining_budget: float,
    bad_weather: bool = False,
) -> bool:
    """Filtros rígidos aplicados antes de qualquer escolha pela IA."""
    if not place.ativo or place.id_origem in excluded_ids:
        return False
    if place.id_origem in request.feedback_rejeitados:
        return False
    if request.accessible and not is_accessible(place):
        return False
    if bad_weather and place.ambiente == Environment.aberto:
        return False
    if not is_open_on(place, request.date):
        return False
    if not fits_budget(place, remaining_budget):
        return False
    return matches_preferences(place, request.preferences)


def filter_candidates(
    candidates: list[Place],
    request: ItineraryRequest,
    *,
    bad_weather: bool = False,
) -> list[Place]:
    return [
        place
        for place in candidates
        if is_eligible(
            place,
            request,
            excluded_ids=set(),
            remaining_budget=request.budget,
            bad_weather=bad_weather,
        )
    ]


def replace_stop(request: ReplaceStopRequest) -> Place:
    """Escolhe a substituta elegível mais próxima da parada trocada e não altera o resto."""
    original = request.original_request
    current = request.current_stops[request.stop_index]
    other_stops = [
        place for index, place in enumerate(request.current_stops) if index != request.stop_index
    ]
    other_cost, _ = calculate_totals(other_stops)
    remaining_budget = original.budget - other_cost
    excluded_ids = {place.id_origem for place in request.current_stops}

    eligible = [
        candidate
        for candidate in request.candidates
        if is_eligible(
            candidate,
            original,
            excluded_ids=excluded_ids,
            remaining_budget=remaining_budget,
        )
    ]
    if not eligible:
        raise LookupError("não há uma parada elegível para substituição")

    return min(
        eligible,
        key=lambda place: distance_km(
            current.latitude, current.longitude, place.latitude, place.longitude
        ),
    )


def calculate_totals(places: list[Place]) -> tuple[float, int]:
    estimated_cost = sum(place.valor_estimado or 0 for place in places)
    estimated_minutes = sum(place.duracao_media_min for place in places)
    return estimated_cost, estimated_minutes
