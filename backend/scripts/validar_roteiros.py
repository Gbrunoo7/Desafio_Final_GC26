"""Validação de qualidade dos roteiros (T1-05, em parceria com o T3).

Gera roteiros para cenários típicos (acessível, chuva, gratuito, pouco tempo...) com os
dados informados e confere, parada a parada, se as regras foram respeitadas. Também audita
os dados para apontar ao T1 o que precisa de ajuste na padronização.

Uso (na pasta backend/):
    .venv/bin/python -m scripts.validar_roteiros                      # fonte configurada (.env)
    .venv/bin/python -m scripts.validar_roteiros --dados limpos.json  # arquivo do T1
    .venv/bin/python -m scripts.validar_roteiros --ia                 # usa o Gemini (AI_API_KEY)
    .venv/bin/python -m scripts.validar_roteiros --json relatorio.json

O clima é simulado (sol ou chuva) para os cenários serem reproduzíveis. Sai com código 1
se algum roteiro violar uma regra; avisos sobre os dados não mudam o código de saída.
"""

import argparse
import asyncio
import json
import sys
from collections import Counter
from dataclasses import dataclass, field
from datetime import date, timedelta
from pathlib import Path

from app.schemas import Environment, ItineraryRequest, ItineraryResponse, Place, PlaceType
from app.services.ai import get_llm_client
from app.services.itinerary import (
    apply_text_constraints,
    is_accessible,
    is_event_on,
    is_open_on,
    known_cost,
    matches_preferences,
)
from app.services.places import load_active_places, load_local_rows, parse_places

SUNNY = {"weather_code": 0, "temperature_max": 27, "temperature_min": 17, "precipitation_probability_max": 5}
RAINY = {"weather_code": 63, "temperature_max": 19, "temperature_min": 14, "precipitation_probability_max": 90}

# Centro de Porto Alegre e limites aproximados do município (para achar coordenadas erradas).
CENTER = {"latitude": -30.0308, "longitude": -51.2300}
POA_BOUNDS = {"lat": (-30.27, -29.93), "lon": (-51.31, -51.01)}
MIN_PLAUSIBLE_VISIT_MIN = 10
MAX_PLAUSIBLE_VISIT_MIN = 360
MAX_STOP_DISTANCE_KM = 15


def next_saturday() -> date:
    today = date.today()
    return today + timedelta(days=(5 - today.weekday()) % 7 or 7)


@dataclass
class Scenario:
    name: str
    request: dict
    rainy: bool = False


def scenarios(day: date) -> list[Scenario]:
    base = {"location": CENTER, "date": day.isoformat(), "transport": "a_pe"}
    return [
        Scenario("padrão", {**base}),
        Scenario("acessível (filtro da tela)", {**base, "accessible": True}),
        Scenario("acessível (só no texto)", {**base, "text": "Sou cadeirante, quero um passeio cultural"}),
        Scenario("dia de chuva", {**base, "preferences": ["parque", "museu"]}, rainy=True),
        Scenario("passeio gratuito", {**base, "budget": 0}),
        Scenario("gratuito (só no texto)", {**base, "text": "Quero passear sem gastar nada"}),
        Scenario("orçamento baixo", {**base, "budget": 30, "preferences": ["cafeteria", "museu"]}),
        Scenario("pouco tempo (2 paradas)", {**base, "max_stops": 2, "transport": "carro"}),
        Scenario("preferência específica", {**base, "preferences": ["teatro"], "budget": 200}),
        Scenario("acessível + chuva + gratuito", {**base, "accessible": True, "budget": 0}, rainy=True),
    ]


@dataclass
class Result:
    scenario: str
    method: str = ""
    stops: list[str] = field(default_factory=list)
    errors: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)


def check_itinerary(
    request: ItineraryRequest, response: ItineraryResponse, rainy: bool, active_ids: set[str]
) -> tuple[list[str], list[str]]:
    """Regras que todo roteiro precisa cumprir (erros) e sinais de dado suspeito (avisos)."""
    errors: list[str] = []
    warnings: list[str] = []
    effective, _ = apply_text_constraints(request)
    places = [p for stop in response.stops for p in (stop.place, *stop.same_venue)]
    ids = [p.id_origem for p in places]

    if not response.stops:
        errors.append("roteiro vazio")
    if len(response.stops) > effective.max_stops:
        errors.append(f"{len(response.stops)} paradas, máximo {effective.max_stops}")
    if len(ids) != len(set(ids)):
        errors.append("lugar repetido no roteiro")

    for place in places:
        tag = f"{place.nome} ({place.id_origem})"
        if place.id_origem not in active_ids:
            errors.append(f"{tag}: inativo ou fora da base")
        if place.id_origem in effective.feedback_rejeitados:
            errors.append(f"{tag}: estava em feedback_rejeitados")
        if effective.accessible and not is_accessible(place):
            errors.append(f"{tag}: sem acessibilidade exigida")
        if rainy and place.ambiente == Environment.aberto:
            errors.append(f"{tag}: ao ar livre em dia de chuva")
        if not is_open_on(place, effective.date):
            errors.append(f"{tag}: fechado no dia")
        if not is_event_on(place, effective.date):
            errors.append(f"{tag}: evento fora da agenda")

    total_known = sum(known_cost(p) or 0 for p in places)
    if total_known > effective.budget + 0.01:
        errors.append(f"custo R$ {total_known:.2f} acima do orçamento R$ {effective.budget:.2f}")
    if abs(response.estimated_cost - total_known) > 0.01:
        errors.append("estimated_cost não bate com a soma das paradas")
    if response.visit_minutes != sum(stop.visit_minutes for stop in response.stops):
        errors.append("visit_minutes não bate com a soma das paradas")
    if effective.budget == 0 and any(known_cost(p) is None for p in places):
        errors.append("passeio gratuito com parada de preço desconhecido")

    if effective.preferences and not any(
        matches_preferences(place, effective.preferences) for place in places
    ):
        warnings.append(f"nenhuma parada combina com {effective.preferences}")
    for stop in response.stops:
        if stop.distance_from_previous_km > MAX_STOP_DISTANCE_KM:
            warnings.append(
                f"{stop.place.nome}: {stop.distance_from_previous_km} km da parada anterior "
                "(coordenada errada?)"
            )
    return errors, warnings


def audit_data(places: list[Place], invalid: int) -> list[str]:
    """Inconsistências de dados para o T1 revisar na padronização."""
    notes = []
    if invalid:
        notes.append(f"{invalid} registro(s) fora do contrato foram descartados pelo backend")
    if not places:
        return notes + ["nenhum lugar ativo"]

    def share(count: int) -> str:
        return f"{count} de {len(places)} ({count / len(places):.0%})"

    odd_duration = [p for p in places if not MIN_PLAUSIBLE_VISIT_MIN <= p.duracao_media_min <= MAX_PLAUSIBLE_VISIT_MIN]
    if odd_duration:
        sample = ", ".join(f"{p.nome}={p.duracao_media_min}min" for p in odd_duration[:5])
        notes.append(f"duração fora de {MIN_PLAUSIBLE_VISIT_MIN}–{MAX_PLAUSIBLE_VISIT_MIN} min: {share(len(odd_duration))} — {sample}")
    outside = [
        p for p in places
        if not (POA_BOUNDS["lat"][0] <= p.latitude <= POA_BOUNDS["lat"][1]
                and POA_BOUNDS["lon"][0] <= p.longitude <= POA_BOUNDS["lon"][1])
    ]
    if outside:
        notes.append(f"coordenadas fora de Porto Alegre: {share(len(outside))} — " + ", ".join(p.nome for p in outside[:5]))
    paid_unknown = [p for p in places if known_cost(p) is None]
    if paid_unknown:
        notes.append(f"sem preço conhecido (nunca entram em passeio gratuito): {share(len(paid_unknown))}")
    no_access = [p for p in places if not is_accessible(p)]
    if no_access:
        notes.append(f"sem acessibilidade comprovada (saem do filtro acessível): {share(len(no_access))}")
    events_no_dates = [
        p for p in places
        if p.tipo == PlaceType.evento and not (p.agenda_evento or {}).get("inicio")
    ]
    if events_no_dates:
        notes.append(f"eventos sem agenda_evento.inicio (não são filtrados por data): {len(events_no_dates)}")
    covered = [p for p in places if p.ambiente != Environment.aberto]
    notes.append(f"opções para dia de chuva (fechado/misto): {share(len(covered))}")
    categories = Counter(p.categoria for p in places)
    notes.append("categorias: " + ", ".join(f"{name}={count}" for name, count in categories.most_common()))
    return notes


async def run(data_path: Path | None, use_ai: bool) -> tuple[list[Result], list[str]]:
    if data_path:
        rows = load_local_rows(data_path)
        parsed = parse_places(rows)
        invalid = len(rows) - len(parsed)
        places = [p for p in parsed if p.ativo]
    else:
        places, invalid = await load_active_places(), 0
    active_ids = {p.id_origem for p in places}
    llm = get_llm_client() if use_ai else None

    # Importado aqui para o script não depender da ordem de import do planner.
    from app.services.planner import create_itinerary

    async def load():
        return places

    results = []
    for scenario in scenarios(next_saturday()):
        forecast = RAINY if scenario.rainy else SUNNY

        async def weather(lat, lon, day, forecast=forecast):
            return {**forecast, "date": day.isoformat()}

        request = ItineraryRequest.model_validate(scenario.request)
        result = Result(scenario.name)
        try:
            response = await create_itinerary(request, load_places=load, fetch_weather=weather, llm=llm)
        except LookupError:
            result.warnings.append("nenhum lugar elegível — faltam dados para este perfil")
            results.append(result)
            continue
        result.method = response.selection_method.value
        result.stops = [stop.place.nome for stop in response.stops]
        result.errors, result.warnings = check_itinerary(request, response, scenario.rainy, active_ids)
        results.append(result)
    return results, audit_data(places, invalid)


def print_report(results: list[Result], audit: list[str]) -> None:
    for result in results:
        status = "ERRO" if result.errors else ("aviso" if result.warnings else "ok")
        method = f" [{result.method}]" if result.method else ""
        print(f"\n[{status:>5}] {result.scenario}{method}")
        if result.stops:
            print("        " + " -> ".join(result.stops))
        for message in result.errors:
            print(f"        ✗ {message}")
        for message in result.warnings:
            print(f"        ! {message}")
    print("\nDados (para o T1):")
    for note in audit:
        print(f"  - {note}")
    failed = sum(bool(r.errors) for r in results)
    print(f"\n{len(results) - failed}/{len(results)} cenários sem violação de regra.")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--dados", type=Path, help="JSON com lugares no contrato (padrão: fonte do .env)")
    parser.add_argument("--ia", action="store_true", help="usar o provedor de IA configurado")
    parser.add_argument("--json", type=Path, help="salvar o relatório em JSON")
    args = parser.parse_args(argv)

    results, audit = asyncio.run(run(args.dados, args.ia))
    print_report(results, audit)
    if args.json:
        args.json.write_text(
            json.dumps(
                {"cenarios": [r.__dict__ for r in results], "dados": audit},
                ensure_ascii=False,
                indent=2,
            ),
            encoding="utf-8",
        )
    return 1 if any(r.errors for r in results) else 0


if __name__ == "__main__":
    sys.exit(main())
