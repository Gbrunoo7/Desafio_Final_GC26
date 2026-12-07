import logging

from typing import Annotated

from fastapi import Body, Depends, FastAPI, HTTPException, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import settings
from app.errors import DataSourceError
from app.examples import CREATE_EXAMPLES, REPLACE_EXAMPLES
from app.schemas import (
    ErrorResponse,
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

DESCRIPTION = """
Backend do MVP **Itinerários Personalizados**: gera roteiros de lazer de até 5 paradas em
Porto Alegre a partir do pedido do usuário, da localização, da acessibilidade e da previsão
do tempo.

- Os lugares vêm do Supabase ou, sem ele configurado, dos dados limpos pelo T1 (`t1/processed/lugares_padronizados.json`).
- A IA só escolhe entre candidatos que passaram pelos filtros rígidos; sem IA, ou se a
  resposta dela for recusada, o roteiro é montado por regras.
- Estimativas são honestas: preço desconhecido é `null` e o deslocamento só é calculado
  com o meio de transporte informado. Avisos para o usuário vêm em `notes`.

Contrato detalhado: `docs/contrato-api-t3.md`.
"""

TAGS = [
    {"name": "Roteiros", "description": "Geração e troca de paradas."},
    {"name": "Sistema", "description": "Estado da API."},
]

ERRORS = {
    404: {"model": ErrorResponse, "description": "Nenhum lugar elegível para os filtros."},
    422: {"description": "Entrada inválida (campos, limites ou índice inexistente)."},
    502: {"model": ErrorResponse, "description": "Fonte de dados indisponível."},
    500: {"model": ErrorResponse, "description": "Erro interno inesperado."},
}

app = FastAPI(
    title="Itinerários Personalizados — API",
    version="0.4.0",
    description=DESCRIPTION,
    openapi_tags=TAGS,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["Content-Type", "Accept"],
)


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


@app.get(
    "/health",
    tags=["Sistema"],
    summary="Verificar se a API está no ar",
    description="Retorna `{\"status\": \"ok\"}` quando o serviço responde.",
)
def health():
    return {"status": "ok"}


@app.post(
    "/itineraries",
    response_model=ItineraryResponse,
    tags=["Roteiros"],
    summary="Gerar roteiro de até 5 paradas",
    description=(
        "Lê os lugares ativos, consulta a previsão do tempo, aplica os filtros rígidos "
        "(acessibilidade, chuva, horário, agenda, orçamento e rejeitados) e escolhe as paradas "
        "pela IA ou por regras. Eventos no mesmo local de outra parada contam como uma só. "
        "Falhas na previsão ou na IA não geram erro: o roteiro segue com fallback."
    ),
    responses=ERRORS,
)
async def create_itinerary_route(
    request: Annotated[ItineraryRequest, Body(openapi_examples=CREATE_EXAMPLES)],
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


REPLACE_DESCRIPTION = (
    "Operação stateless: o app envia os filtros originais, as paradas atuais e a posição a "
    "trocar. Aplica os mesmos filtros da criação, considera o orçamento restante, evita lugares "
    "já no roteiro e escolhe a opção que combina com as preferências e está mais perto da "
    "parada trocada. Só essa posição muda; distâncias e totais são recalculados."
)


@app.post(
    "/itineraries/stops/replace",
    response_model=ReplaceStopResponse,
    tags=["Roteiros"],
    summary="Trocar uma parada",
    description=REPLACE_DESCRIPTION,
    responses=ERRORS,
)
async def replace_stop_route(
    request: Annotated[ReplaceStopRequest, Body(openapi_examples=REPLACE_EXAMPLES)],
    load_places: PlacesLoader = Depends(get_places_loader),
    fetch_weather: WeatherFetcher = Depends(get_weather_fetcher),
):
    return await _replace(request, None, load_places, fetch_weather)


@app.post(
    "/itineraries/{itinerary_id}/stops/{stop_index}/replace",
    response_model=ReplaceStopResponse,
    tags=["Roteiros"],
    summary="Trocar uma parada (rota de compatibilidade)",
    description=REPLACE_DESCRIPTION
    + " Mesmo corpo da rota principal; devolve o `itinerary_id` da URL. "
    "`stop_index` da URL deve ser igual ao do corpo.",
    responses=ERRORS,
)
async def replace_stop_legacy_route(
    itinerary_id: str,
    stop_index: int,
    request: Annotated[ReplaceStopRequest, Body(openapi_examples=REPLACE_EXAMPLES)],
    load_places: PlacesLoader = Depends(get_places_loader),
    fetch_weather: WeatherFetcher = Depends(get_weather_fetcher),
):
    if stop_index != request.stop_index:
        raise HTTPException(
            status_code=422,
            detail="stop_index da URL difere de stop_index da requisição",
        )
    return await _replace(request, itinerary_id, load_places, fetch_weather)
