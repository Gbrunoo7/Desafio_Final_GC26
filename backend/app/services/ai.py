"""Geração do roteiro a partir de candidatos já filtrados.

A chamada ao provedor de LLM ainda depende da escolha do provedor. Esta parte valida a
resposta, independentemente de quem a gerou: a IA só pode escolher candidatos elegíveis.
"""

from pathlib import Path

from app.schemas import Place

PROMPT_PATH = Path(__file__).resolve().parents[3] / "prompts" / "itinerario_v1.md"


class AISelectionError(ValueError):
    """A resposta da IA não respeita o contrato e deve ser rejeitada."""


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
        selected.append({"place": by_id[place_id], "justification": justification})
    return selected


def load_prompt_template() -> str:
    return PROMPT_PATH.read_text(encoding="utf-8")
