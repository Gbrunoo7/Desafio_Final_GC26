"""Seleção das paradas pela IA a partir de candidatos já filtrados.

Provedor: Google Gemini (API REST `generateContent`), ativado por `AI_API_KEY`.
Sem chave, ou se a resposta for rejeitada, o roteiro é montado por regras.
"""

import asyncio
import json
import re
import time
from collections import Counter
from pathlib import Path
from typing import Protocol

import httpx

from app.config import REPO_ROOT, settings
from app.schemas import ItineraryRequest, Location, Place
from app.services.itinerary import calculate_totals, distance_between, matches_preferences

PROMPT_PATH = REPO_ROOT / "prompts" / "itinerario_v3.md"
MAX_AI_CANDIDATES = 30
# Com os dados reais, os 30 mais próximos do centro eram só praças, cafés e restaurantes:
# um pedido de teatro chegava à IA sem nenhum teatro. A lista garante variedade.
MAX_AI_PREFERRED = 12
MAX_AI_PER_CATEGORY = 6
# Roteiro "completo": a IA deve tentar pelo menos esse número de paradas.
MIN_AI_STOPS = 3
# 503 = modelo sobrecarregado, costuma passar em instantes. Repete uma vez, só se o primeiro
# 503 chegou rápido, para a soma das tentativas caber no timeout do app.
RETRY_STATUS = 503
RETRY_DELAY_SECONDS = 0.5


class LLMClient(Protocol):
    async def complete(self, prompt: str) -> str: ...


class AISelectionError(ValueError):
    """A resposta da IA não respeita o contrato e deve ser rejeitada."""


class AIUnavailableError(RuntimeError):
    """O provedor de IA falhou ou não respondeu."""


class GeminiClient:
    """Cliente mínimo da API do Gemini, pedindo resposta em JSON."""

    def __init__(
        self,
        api_key: str,
        model: str,
        base_url: str,
        timeout: float,
        client: httpx.AsyncClient | None = None,
        thinking_budget: int | None = 0,
    ):
        self.api_key = api_key
        self.thinking_budget = thinking_budget
        self.url = f"{base_url.rstrip('/')}/models/{model}:generateContent"
        self.timeout = timeout
        self.client = client

    async def _post(self, body: dict, headers: dict, timeout: float) -> httpx.Response:
        if self.client is None:
            async with httpx.AsyncClient(timeout=timeout) as client:
                return await client.post(self.url, json=body, headers=headers)
        return await self.client.post(self.url, json=body, headers=headers, timeout=timeout)

    async def complete(self, prompt: str) -> str:
        body = {
            "contents": [{"role": "user", "parts": [{"text": prompt}]}],
            "generationConfig": {"responseMimeType": "application/json", "temperature": 0.4},
        }
        if self.thinking_budget is not None:
            body["generationConfig"]["thinkingConfig"] = {"thinkingBudget": self.thinking_budget}
        # A chave vai no cabeçalho, nunca na URL (não aparece em logs de acesso).
        headers = {"x-goog-api-key": self.api_key}
        started = time.monotonic()
        response = await self._post(body, headers, self.timeout)
        remaining = self.timeout - (time.monotonic() - started) - RETRY_DELAY_SECONDS
        if response.status_code == RETRY_STATUS and remaining >= self.timeout / 2:
            await asyncio.sleep(RETRY_DELAY_SECONDS)
            response = await self._post(body, headers, remaining)
        response.raise_for_status()
        data = response.json()
        try:
            parts = data["candidates"][0]["content"]["parts"]
        except (KeyError, IndexError, TypeError) as error:
            # Sem candidato: bloqueio de segurança ou resposta vazia.
            raise AIUnavailableError("Gemini não devolveu conteúdo") from error
        return "".join(
            part.get("text", "")
            for part in parts
            if isinstance(part, dict) and not part.get("thought")
        )


def get_llm_client() -> LLMClient | None:
    if not settings.ai_api_key:
        return None
    return GeminiClient(
        api_key=settings.ai_api_key,
        model=settings.ai_model,
        base_url=settings.ai_api_url,
        timeout=settings.ai_timeout_seconds,
        thinking_budget=settings.ai_thinking_budget,
    )


def load_prompt_template(path: Path = PROMPT_PATH) -> str:
    return path.read_text(encoding="utf-8")


def shortlist(
    candidates: list[Place], origin: Location, preferences: list[str] | None = None
) -> list[Place]:
    """Limita o prompt a MAX_AI_CANDIDATES lugares próximos, com variedade.

    1. Os mais próximos que combinam com as preferências (até MAX_AI_PREFERRED), alternando
       entre elas: em "museu e café", cafés perto do Centro não podem ocupar todas as vagas e
       deixar os museus de fora do prompt.
    2. Os mais próximos, com no máximo MAX_AI_PER_CATEGORY por categoria.
    3. Se ainda sobrar espaço (poucas categorias), os mais próximos restantes.
    """
    ordered = sorted(candidates, key=lambda place: distance_between(origin, place))
    chosen: dict[str, Place] = {}
    for place in balanced_preferred(ordered, preferences or [], MAX_AI_PREFERRED):
        chosen[place.id_origem] = place
    per_category = Counter(place.categoria for place in chosen.values())
    for place in ordered:
        if len(chosen) >= MAX_AI_CANDIDATES:
            break
        if place.id_origem not in chosen and per_category[place.categoria] < MAX_AI_PER_CATEGORY:
            chosen[place.id_origem] = place
            per_category[place.categoria] += 1
    for place in ordered:
        if len(chosen) >= MAX_AI_CANDIDATES:
            break
        chosen.setdefault(place.id_origem, place)
    return sorted(chosen.values(), key=lambda place: distance_between(origin, place))


def balanced_preferred(ordered: list[Place], preferences: list[str], limit: int) -> list[Place]:
    """Até `limit` lugares que combinam com as preferências, um de cada preferência por vez."""
    queues = [
        [place for place in ordered if matches_preferences(place, [preference])]
        for preference in preferences
    ]
    picked: dict[str, Place] = {}
    while len(picked) < limit and any(queues):
        for queue in queues:
            while queue and queue[0].id_origem in picked:
                queue.pop(0)
            if queue and len(picked) < limit:
                place = queue.pop(0)
                picked[place.id_origem] = place
    return list(picked.values())


def candidate_summary(place: Place, origin: Location) -> dict:
    return {
        "id_origem": place.id_origem,
        "nome": place.nome,
        "categoria": place.categoria,
        "tipo": place.tipo.value,
        "ambiente": place.ambiente.value,
        "custo_tipo": place.custo_tipo.value,
        "valor_estimado": place.valor_estimado,
        "duracao_media_min": place.duracao_media_min,
        "distancia_usuario_km": round(distance_between(origin, place), 2),
        "acessibilidade": place.acessibilidade.selo.value,
        "tags": place.tags_extras,
        "descricao": (place.descricao or "")[:200] or None,
    }


def build_prompt(
    request: ItineraryRequest,
    weather: dict,
    candidates: list[Place],
    liked: list[Place],
    preferences: list[str] | None = None,
) -> str:
    min_stops = max(1, min(MIN_AI_STOPS, request.max_stops, len(candidates)))
    values = {
        "{min_stops}": str(min_stops),
        "{max_stops}": str(request.max_stops),
        "{date}": request.date.isoformat(),
        "{budget}": f"{request.budget:.2f}",
        "{text}": request.text or "(não informado)",
        # O app manda preferences vazio; as categorias lidas do texto ("museu", "cafeteria")
        # entram aqui para a IA saber que cada uma deve aparecer no roteiro.
        "{preferences}": ", ".join(preferences or request.preferences) or "(não informadas)",
        "{liked}": ", ".join(f"{p.nome} ({p.categoria})" for p in liked) or "(nenhum)",
        "{weather}": json.dumps(weather, ensure_ascii=False),
        "{candidates}": json.dumps(
            [candidate_summary(place, request.location) for place in candidates],
            ensure_ascii=False,
        ),
    }
    # Uma única passada: texto do usuário com "{candidates}" não é expandido de novo.
    return re.sub(
        r"\{\w+\}",
        lambda match: values.get(match.group(0), match.group(0)),
        load_prompt_template(),
    )


def parse_ai_json(text: str) -> dict:
    """Aceita JSON puro ou dentro de bloco ```json."""
    fenced = re.search(r"```(?:json)?\s*(\{.*?\})\s*```", text, re.DOTALL)
    raw = fenced.group(1) if fenced else text[text.find("{") : text.rfind("}") + 1]
    try:
        data = json.loads(raw)
    except json.JSONDecodeError as error:
        raise AISelectionError("resposta da IA não é JSON válido") from error
    if not isinstance(data, dict):
        raise AISelectionError("resposta da IA deve ser um objeto JSON")
    return data


def validate_ai_selection(response: dict, eligible: list[Place], max_stops: int) -> list[dict]:
    """Valida o JSON da IA e devolve as paradas na ordem escolhida.

    Formato esperado: {"stops": [{"id_origem": "...", "justificativa": "..."}]}
    """
    stops = response.get("stops") if isinstance(response, dict) else None
    if not isinstance(stops, list) or not stops:
        raise AISelectionError("resposta da IA sem lista de paradas")
    if len(stops) > min(max_stops, 5):
        raise AISelectionError("IA retornou mais paradas que o permitido")

    by_id = {place.id_origem: place for place in eligible}
    seen: set[str] = set()
    selected = []
    for stop in stops:
        if not isinstance(stop, dict):
            raise AISelectionError("parada em formato inválido")
        place_id = stop.get("id_origem")
        if not isinstance(place_id, str) or place_id not in by_id:
            raise AISelectionError(f"IA escolheu um lugar não elegível: {place_id!r}")
        if place_id in seen:
            raise AISelectionError(f"IA repetiu o lugar {place_id!r}")
        seen.add(place_id)
        justification = stop.get("justificativa")
        if justification is not None and not isinstance(justification, str):
            raise AISelectionError("justificativa deve ser texto")
        selected.append({"place": by_id[place_id], "justification": (justification or "")[:500] or None})
    return selected


async def select_with_ai(
    llm: LLMClient,
    request: ItineraryRequest,
    weather: dict,
    candidates: list[Place],
    liked: list[Place],
    preferences: list[str] | None = None,
) -> list[dict]:
    preferences = preferences or request.preferences
    allowed = shortlist(candidates, request.location, preferences)
    prompt = build_prompt(request, weather, allowed, liked, preferences)
    try:
        text = await llm.complete(prompt)
    except Exception as error:  # qualquer falha do provedor vira fallback controlado
        # Só o tipo e o status HTTP vão para o log (nunca a URL ou o corpo da resposta).
        status_code = getattr(getattr(error, "response", None), "status_code", None)
        cause = type(error).__name__ + (f" HTTP {status_code}" if status_code else "")
        raise AIUnavailableError(f"provedor de IA indisponível: {cause}") from error

    selected = validate_ai_selection(parse_ai_json(text), allowed, request.max_stops)
    total_cost, _ = calculate_totals([item["place"] for item in selected])
    if total_cost > request.budget:
        raise AISelectionError("IA ultrapassou o orçamento")
    return selected
