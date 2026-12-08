"""Orquestra o fluxo em tempo real: dados -> clima -> filtros -> IA ou regras -> resposta."""

import logging
from collections.abc import Awaitable, Callable
from datetime import date
from uuid import uuid4

from app.schemas import (
    ItineraryRequest,
    ItineraryResponse,
    Place,
    ReplaceStopRequest,
    ReplaceStopResponse,
    SelectionMethod,
)
from app.services.ai import (
    MIN_AI_STOPS,
    AISelectionError,
    AIUnavailableError,
    LLMClient,
    select_with_ai,
)
from app.services.itinerary import (
    apply_text_constraints,
    build_stops,
    explain_no_candidates,
    filter_candidates,
    group_same_venue,
    infer_preferences,
    plan_by_rules,
    replace_stop,
    rule_justification,
    summarize,
)
from app.services.weather import WeatherUnavailableError, is_bad_weather

logger = logging.getLogger(__name__)

AI_FALLBACK_NOTE = (
    "A sugestão inteligente não estava disponível agora; o roteiro foi montado "
    "automaticamente pelas regras de distância, preferências e orçamento."
)

PlacesLoader = Callable[[], Awaitable[list[Place]]]
WeatherFetcher = Callable[[float, float, date], Awaitable[dict]]


async def get_weather(fetch_weather: WeatherFetcher, request: ItineraryRequest) -> tuple[dict, bool]:
    """Fallback explícito: sem previsão, o roteiro segue sem o filtro de chuva."""
    try:
        forecast = await fetch_weather(
            request.location.latitude, request.location.longitude, request.date
        )
    except WeatherUnavailableError:
        logger.warning("previsão indisponível; seguindo sem filtro de clima")
        return {"available": False}, False
    bad_weather = is_bad_weather(forecast)
    # `outdoor_filtered` diz ao app se o filtro de chuva foi aplicado: a regra inclui tempestade
    # (códigos 95-99) mesmo abaixo de 50%, e o app não deve tentar refazer essa conta sozinho.
    return {**forecast, "available": True, "outdoor_filtered": bad_weather}, bad_weather


def complete_short_itinerary(groups, eligible, request: ItineraryRequest, preferences: list[str]):
    """A IA às vezes lê "museu e café" ao pé da letra e para em 2 paradas, embora o prompt peça
    pelo menos 3. Completa pelas regras (perto da última parada, outra categoria, dentro do
    orçamento); se o usuário pediu menos paradas (`max_stops`), nada é acrescentado."""
    target = min(MIN_AI_STOPS, request.max_stops)
    if len(groups) >= target:
        return []
    return [
        (main, rule_justification(main, preferences, request.accessible), extras)
        for main, _, extras in plan_by_rules(
            eligible, request, preferences, start=groups, target_stops=target
        )
    ]


async def create_itinerary(
    request: ItineraryRequest,
    *,
    load_places: PlacesLoader,
    fetch_weather: WeatherFetcher,
    llm: LLMClient | None,
) -> ItineraryResponse:
    request, text_notes = apply_text_constraints(request)
    places = await load_places()
    weather, bad_weather = await get_weather(fetch_weather, request)

    eligible = filter_candidates(places, request, bad_weather=bad_weather)
    if not eligible:
        raise LookupError(explain_no_candidates(places, request, bad_weather=bad_weather))

    preferences = request.preferences or infer_preferences(request.text, eligible)
    liked = [place for place in places if place.id_origem in request.feedback_aprovados]

    groups = None
    method = SelectionMethod.regras
    if llm is not None:
        try:
            chosen = await select_with_ai(llm, request, weather, eligible, liked, preferences)
            groups = group_same_venue([(item["place"], item["justification"]) for item in chosen])
            groups += complete_short_itinerary(groups, eligible, request, preferences)
            method = SelectionMethod.ia
        except (AISelectionError, AIUnavailableError) as error:
            logger.warning("resposta da IA descartada (%s); usando regras", error)
            text_notes.append(AI_FALLBACK_NOTE)

    if groups is None:
        groups = [
            (main, rule_justification(main, preferences, request.accessible), extras)
            for main, _, extras in plan_by_rules(eligible, request, preferences)
        ]

    stops = build_stops(groups, request.location, request.transport)
    summary = summarize(stops, request.transport)
    summary["notes"] = text_notes + summary["notes"]
    return ItineraryResponse(
        itinerary_id=str(uuid4()),
        weather=weather,
        stops=stops,
        selection_method=method,
        **summary,
    )


async def replace_itinerary_stop(
    request: ReplaceStopRequest,
    *,
    itinerary_id: str | None,
    load_places: PlacesLoader,
    fetch_weather: WeatherFetcher,
) -> ReplaceStopResponse:
    original, text_notes = apply_text_constraints(request.original_request)
    request = request.model_copy(update={"original_request": original})
    candidates = request.candidates or await load_places()
    _, bad_weather = await get_weather(fetch_weather, original)

    # O app manda preferences vazio: as categorias citadas no texto guiam a troca.
    preferences = original.preferences or infer_preferences(original.text, candidates)
    replacement = replace_stop(
        request, candidates, bad_weather=bad_weather, preferences=preferences
    )

    groups = [(stop.place, stop.justification, stop.same_venue) for stop in request.current_stops]
    groups[request.stop_index] = (
        replacement,
        rule_justification(replacement, preferences, original.accessible),
        [],
    )
    stops = build_stops(groups, original.location, original.transport)
    summary = summarize(stops, original.transport)
    summary["notes"] = text_notes + summary["notes"]
    return ReplaceStopResponse(
        itinerary_id=itinerary_id or str(uuid4()),
        stops=stops,
        replaced_index=request.stop_index,
        **summary,
    )
