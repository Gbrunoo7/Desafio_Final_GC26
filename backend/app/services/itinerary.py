"""Filtros rígidos, montagem do roteiro por regras e cálculos de custo, tempo e distância."""

import re
import unicodedata
from datetime import date, datetime
from math import asin, cos, radians, sin, sqrt

from app.schemas import (
    AccessibilitySeal,
    CostType,
    Environment,
    ItineraryRequest,
    ItineraryStop,
    Location,
    Place,
    PlaceType,
    RampStatus,
    ReplaceStopRequest,
    ScheduleStatus,
    TransportMode,
)

WEEKDAY_KEYS = ("seg", "ter", "qua", "qui", "sex", "sab", "dom")

# Evento a até esta distância de outro item é considerado no mesmo local (uma parada só).
SAME_VENUE_KM = 0.05

# Velocidade média (km/h) e fator de desvio sobre a linha reta, por meio de transporte.
# Estimativas grosseiras para cidade; não consideram trânsito nem espera real.
TRAVEL_SPEED_KMH = {
    TransportMode.a_pe: 4.5,
    TransportMode.bicicleta: 12.0,
    TransportMode.transporte_publico: 15.0,
    TransportMode.carro: 22.0,
}
ROUTE_DETOUR_FACTOR = 1.3

# Pesos da montagem por regras, em km equivalentes de deslocamento.
REPEATED_CATEGORY_PENALTY_KM = 3.0
PREFERENCE_BONUS_KM = 2.0
# Na troca, mesma categoria ou categoria pedida só contam até esta distância da trocada.
SAME_CATEGORY_MAX_KM = 5.0

# Palavras comuns no pedido do usuário que apontam para uma categoria.
SYNONYMS = {
    "cafe": "cafeteria",
    "almoco": "restaurante",
    "almocar": "restaurante",
    "jantar": "restaurante",
    "comer": "restaurante",
    "natureza": "parque",
    "ar livre": "parque",
    "arte": "museu",
    "peca": "teatro",
    "livro": "biblioteca",
    "feirinha": "feira",
    "brique": "feira",
    # Não é categoria: casa com a tag "area=Artesanato" dos espaços do Mapa da Cultura.
    "artesanato": "artesanato",
}


def normalize(text: str) -> str:
    decomposed = unicodedata.normalize("NFKD", text.lower())
    return "".join(char for char in decomposed if not unicodedata.combining(char))


def distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Distância em linha reta (Haversine)."""
    lat1, lon1, lat2, lon2 = map(radians, (lat1, lon1, lat2, lon2))
    a = sin((lat2 - lat1) / 2) ** 2 + cos(lat1) * cos(lat2) * sin((lon2 - lon1) / 2) ** 2
    return 2 * 6371.0 * asin(sqrt(a))


def distance_between(origin: Location | Place, place: Place) -> float:
    return distance_km(origin.latitude, origin.longitude, place.latitude, place.longitude)


# ---------------------------------------------------------------- filtros rígidos


def is_open_on(place: Place, day: date) -> bool:
    """Só considera fechado quando o horário estruturado diz isso; não inventa fechamento."""
    schedule = place.horario_funcionamento
    if schedule.status != ScheduleStatus.estruturado or not schedule.dias:
        return True
    key = WEEKDAY_KEYS[day.weekday()]
    if key not in schedule.dias:
        return True
    return schedule.dias[key] is not None


def _parse_agenda_date(value) -> date | None:
    if not isinstance(value, str):
        return None
    try:
        return datetime.fromisoformat(value).date()
    except ValueError:
        try:
            return date.fromisoformat(value)
        except ValueError:
            return None


def is_event_on(place: Place, day: date) -> bool:
    """Evento só entra se a data pedida estiver entre `inicio` e `fim` da agenda.

    Formato de agenda proposto ao T1/T2: {"inicio": ISO 8601, "fim": ISO 8601}.
    Se a agenda não tiver esses campos, o evento não é descartado por data.
    """
    if place.tipo != PlaceType.evento or not place.agenda_evento:
        return True
    start = _parse_agenda_date(place.agenda_evento.get("inicio"))
    end = _parse_agenda_date(place.agenda_evento.get("fim"))
    if start and day < start:
        return False
    if end and day > end:
        return False
    return True


def is_accessible(place: Place) -> bool:
    if place.acessibilidade.tem_rampa == RampStatus.nao:
        return False
    return place.acessibilidade.selo != AccessibilitySeal.nao_informada


def fits_budget(place: Place, remaining_budget: float) -> bool:
    if place.valor_estimado is not None:
        return place.valor_estimado <= remaining_budget
    if place.custo_tipo == CostType.gratis:
        return True
    # Preço desconhecido (pago sem valor ou não informado) só entra se ainda houver orçamento:
    # num passeio gratuito não dá para garantir que não haverá gasto.
    return remaining_budget > 0


def known_cost(place: Place) -> float | None:
    """Preço conhecido do lugar; None quando não há dados (nunca assume gratuito)."""
    if place.valor_estimado is not None:
        return place.valor_estimado
    if place.custo_tipo == CostType.gratis:
        return 0.0
    return None


def is_same_venue(a: Place, b: Place) -> bool:
    """Evento no mesmo endereço físico de outro item conta como a mesma parada."""
    if PlaceType.evento not in (a.tipo, b.tipo):
        return False
    return distance_between(a, b) <= SAME_VENUE_KM


def matches_preferences(place: Place, preferences: list[str]) -> bool:
    if not preferences:
        return False
    searchable = normalize(" ".join([place.categoria] + place.tags_extras))
    return any(normalize(preference) in searchable for preference in preferences)


def is_eligible(
    place: Place,
    request: ItineraryRequest,
    *,
    excluded_ids: set[str],
    remaining_budget: float,
    bad_weather: bool = False,
) -> bool:
    """Filtros rígidos aplicados antes de qualquer escolha (regras ou IA)."""
    if not place.ativo or place.id_origem in excluded_ids:
        return False
    if place.id_origem in request.feedback_rejeitados:
        return False
    if request.accessible and not is_accessible(place):
        return False
    if bad_weather and place.ambiente == Environment.aberto:
        return False
    if not is_open_on(place, request.date) or not is_event_on(place, request.date):
        return False
    return fits_budget(place, remaining_budget)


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


def explain_no_candidates(
    candidates: list[Place],
    request: ItineraryRequest,
    *,
    bad_weather: bool = False,
) -> str:
    """Diz qual filtro esvaziou a lista, para o app sugerir o que afrouxar.

    Os filtros são aplicados um a um; o que zera a lista é o motivo. Se um filtro anterior
    tirou lugares que passariam nesse, ele é citado também (ex.: chuva tirou os parques gratuitos).
    """
    budget_text = f"{request.budget:.2f}".replace(".", ",")
    # (filtro, mensagem quando ele zera a lista, complemento quando ele tirou opções que serviriam)
    steps = [
        (
            lambda place: place.ativo,
            "Ainda não há lugares disponíveis. Tente novamente mais tarde.",
            None,
        ),
        (
            lambda place: place.id_origem not in request.feedback_rejeitados,
            "Todos os lugares disponíveis estão entre os que você marcou como \"não gostei\".",
            "Os lugares que você marcou como \"não gostei\" também ficaram de fora.",
        ),
        (
            lambda place: not request.accessible or is_accessible(place),
            "Nenhum lugar com acessibilidade comprovada atende a esse pedido. "
            "Tente outra combinação de preferências.",
            "Lugares sem acessibilidade comprovada também ficaram de fora.",
        ),
        (
            lambda place: not bad_weather or place.ambiente != Environment.aberto,
            "Com a previsão de chuva, só sobraram lugares ao ar livre. Tente outra data.",
            "Com a previsão de chuva para essa data, os lugares ao ar livre também ficaram de fora.",
        ),
        (
            lambda place: is_open_on(place, request.date) and is_event_on(place, request.date),
            "Nenhum lugar abre na data escolhida. Tente outra data.",
            "Lugares fechados nessa data também ficaram de fora.",
        ),
        (
            lambda place: fits_budget(place, request.budget),
            "Nenhum lugar com entrada gratuita confirmada atende a esse pedido. "
            "Aumente o orçamento para incluir lugares com preço não informado."
            if request.budget <= 0
            else f"Nenhum lugar cabe no orçamento de R$ {budget_text}. Aumente o orçamento.",
            None,
        ),
    ]
    remaining = list(candidates)
    removed_by: list[tuple[list[Place], str | None]] = []
    for keep, message, hint in steps:
        kept = [place for place in remaining if keep(place)]
        if not kept:
            hints = [
                earlier_hint
                for removed, earlier_hint in removed_by
                if earlier_hint and any(keep(place) for place in removed)
            ]
            return " ".join([message, *hints])
        removed_by.append(([place for place in remaining if not keep(place)], hint))
        remaining = kept
    return "Nenhum lugar atende aos filtros informados."


# ---------------------------------------------------------------- preferências


def infer_preferences(text: str | None, places: list[Place]) -> list[str]:
    """Extrai categorias e tags citadas no texto livre (usado quando não há IA)."""
    if not text:
        return []
    normalized = f" {normalize(text)} "
    vocabulary = {normalize(place.categoria) for place in places}
    vocabulary |= {normalize(tag) for place in places for tag in place.tags_extras}

    found = []
    for term in sorted(vocabulary):
        if f" {term.replace('_', ' ')} " in normalized and term not in found:
            found.append(term)
    for word, category in SYNONYMS.items():
        if f" {word} " in normalized and category not in found:
            found.append(category)
    return found


# ---------------------------------------------------------------- restrições do texto

# Termos que indicam necessidade de acessibilidade física.
ACCESSIBILITY_TERMS = (
    "cadeirante",
    "cadeira de rodas",
    "mobilidade reduzida",
    "acessivel",
    "acessiveis",
    "acessibilidade",
    "rampa",
    "deficiencia",
    "deficiente",
    "pcd",
    "muleta",
    "muletas",
    "andador",
)
# Palavras logo antes do termo que anulam o pedido ("não precisa ser acessível")
# ou mudam o sentido ("preço acessível").
ACCESSIBILITY_BLOCKERS = {"nao", "dispenso", "preco", "precos", "valor", "valores", "custo"}
BLOCKER_WINDOW_WORDS = 3

FREE_PATTERNS = (
    r"\bsem gastar(?: nada| dinheiro)?\b(?! muito| tanto| demais| mais)",
    r"\bnao (?:quero|posso|vou) gastar(?: nada| dinheiro)?\b(?! muito| tanto| demais| mais)",
    r"\b(?:tudo|so|somente|apenas) (?:de graca|gratis|gratuito|coisas? gratuitas?|lugares? gratuitos?)",
    r"\bzero reais\b",
)
_NUMBER = r"(?<![\d.,])(\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?)"
MONEY_PATTERNS = (
    r"r\$\s*" + _NUMBER,
    _NUMBER + r"\s*(?:reais|real|contos?|pilas?)\b",
)


def _parse_money(raw: str) -> float:
    if re.fullmatch(r"\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?", raw):
        raw = raw.replace(".", "")
    return float(raw.replace(",", "."))


def text_requires_accessibility(text: str | None) -> bool:
    if not text:
        return False
    words = normalize(text).replace(",", " ").replace(".", " ").split()
    joined = " ".join(words)
    for term in ACCESSIBILITY_TERMS:
        for match in re.finditer(rf"\b{re.escape(term)}\b", joined):
            before = joined[: match.start()].split()[-BLOCKER_WINDOW_WORDS:]
            if not ACCESSIBILITY_BLOCKERS & set(before):
                return True
    return False


def text_budget_cap(text: str | None) -> float | None:
    """Teto de gasto citado no texto. Com vários valores, usa o maior (limite superior)."""
    if not text:
        return None
    normalized = normalize(text)
    if any(re.search(pattern, normalized) for pattern in FREE_PATTERNS):
        return 0.0
    values = [
        _parse_money(match.group(1))
        for pattern in MONEY_PATTERNS
        for match in re.finditer(pattern, normalized)
    ]
    return max(values) if values else None


def apply_text_constraints(request: ItineraryRequest) -> tuple[ItineraryRequest, list[str]]:
    """Aplica restrições ditas no texto livre. Só restringe: nunca afrouxa os filtros da tela."""
    updates: dict = {}
    notes: list[str] = []
    if not request.accessible and text_requires_accessibility(request.text):
        updates["accessible"] = True
        notes.append("Pelo seu pedido, incluímos apenas lugares com acessibilidade.")
    cap = text_budget_cap(request.text)
    if cap is not None and cap < request.budget:
        updates["budget"] = cap
        notes.append(
            f"Pelo seu pedido, o orçamento considerado foi de R$ {cap:.2f}".replace(".", ",") + "."
        )
    if not updates:
        return request, notes
    return request.model_copy(update=updates), notes


# ---------------------------------------------------------------- montagem por regras

Group = tuple[Place, str | None, list[Place]]


def group_same_venue(selection: list[tuple[Place, str | None]]) -> list[Group]:
    """Junta itens do mesmo local numa parada só; o evento vira o item principal."""
    groups: list[list] = []
    for place, justification in selection:
        for group in groups:
            if any(is_same_venue(place, member) for member in [group[0], *group[2]]):
                if place.tipo == PlaceType.evento and group[0].tipo != PlaceType.evento:
                    group[2].insert(0, group[0])
                    group[0] = place
                else:
                    group[2].append(place)
                group[1] = group[1] or justification
                break
        else:
            groups.append([place, justification, []])
    return [(main, justification, extras) for main, justification, extras in groups]


def plan_by_rules(
    candidates: list[Place],
    request: ItineraryRequest,
    preferences: list[str],
    *,
    start: list[Group] | None = None,
    target_stops: int | None = None,
) -> list[Group]:
    """Roteiro guloso: próxima parada mais perto, variando categorias e respeitando o orçamento total.

    Eventos no mesmo local de uma parada escolhida entram junto com ela, sem ocupar outra vaga.
    Usado quando não há IA configurada ou quando a resposta da IA é rejeitada.

    Com `start` (paradas já escolhidas, ex.: pela IA), continua a partir da última delas até
    `target_stops` e devolve só as paradas novas.
    """
    start = start or []
    chosen: list[Place] = [place for main, _, extras in start for place in (main, *extras)]
    used_categories: set[str] = {place.categoria for place in chosen}
    remaining_budget = request.budget - sum(known_cost(place) or 0 for place in chosen)
    position: Location | Place = start[-1][0] if start else request.location
    stops = len(start)
    already = len(chosen)
    limit = min(target_stops or request.max_stops, request.max_stops)

    while stops < limit:
        chosen_ids = {place.id_origem for place in chosen}
        pool = [
            place
            for place in candidates
            if place.id_origem not in chosen_ids
            and not any(is_same_venue(place, other) for other in chosen)
            and fits_budget(place, remaining_budget)
        ]
        if not pool:
            break

        def score(place: Place) -> float:
            value = distance_between(position, place)
            if place.categoria in used_categories:
                value += REPEATED_CATEGORY_PENALTY_KM
            if matches_preferences(place, preferences):
                value -= PREFERENCE_BONUS_KM
            return value

        best = min(pool, key=score)
        remaining_budget -= known_cost(best) or 0
        companions = []
        for place in pool:
            if place is not best and is_same_venue(place, best) and fits_budget(place, remaining_budget):
                companions.append(place)
                remaining_budget -= known_cost(place) or 0

        chosen.extend([best, *companions])
        used_categories.update(place.categoria for place in (best, *companions))
        position = best
        stops += 1

    return group_same_venue([(place, None) for place in chosen[already:]])


def rule_justification(place: Place, preferences: list[str], accessible: bool) -> str:
    if matches_preferences(place, preferences):
        sentence = "Combina com o que você pediu."
    else:
        sentence = f"Opção de {place.categoria.replace('_', ' ')} próxima do trajeto."
    extras = []
    if accessible and place.acessibilidade.selo == AccessibilitySeal.confirmada:
        extras.append("acessibilidade confirmada")
    if place.custo_tipo == CostType.gratis:
        extras.append("entrada gratuita")
    if extras:
        sentence += f" Tem {' e '.join(extras)}."
    if known_cost(place) is None:
        sentence += " Preço não informado."
    return sentence


# ---------------------------------------------------------------- troca de parada


def replace_stop(
    request: ReplaceStopRequest,
    candidates: list[Place] | None = None,
    *,
    bad_weather: bool = False,
    preferences: list[str] | None = None,
) -> Place:
    """Escolhe uma substituta elegível sem alterar o resto do roteiro.

    "Trocar" pede outra opção do mesmo tipo: um café vira outro café, não um restaurante.
    Ordem: mesma categoria da parada trocada, depois o que o pedido pede (`preferences`, ou as
    categorias lidas do texto), as duas só até SAME_CATEGORY_MAX_KM da trocada (um museu a 13 km
    não serve para um passeio a pé); depois evita repetir a categoria de outra parada e, por
    fim, fica com a mais perto da parada trocada.
    """
    original = request.original_request
    replaced_stop = request.current_stops[request.stop_index]
    others = [
        stop for index, stop in enumerate(request.current_stops) if index != request.stop_index
    ]
    other_cost, _ = calculate_totals([p for stop in others for p in (stop.place, *stop.same_venue)])
    every_current = [p for stop in request.current_stops for p in (stop.place, *stop.same_venue)]
    excluded_ids = {place.id_origem for place in every_current}
    pool = request.candidates if candidates is None else candidates
    if preferences is None:
        preferences = original.preferences or infer_preferences(original.text, pool)

    eligible = [
        candidate
        for candidate in pool
        if is_eligible(
            candidate,
            original,
            excluded_ids=excluded_ids,
            remaining_budget=original.budget - other_cost,
            bad_weather=bad_weather,
        )
        and not any(is_same_venue(candidate, current) for current in every_current)
    ]
    if not eligible:
        raise LookupError("não há uma parada elegível para substituição")

    replaced = replaced_stop.place
    other_categories = {stop.place.categoria for stop in others}

    def rank(place: Place) -> tuple:
        distance = distance_between(replaced, place)
        nearby = distance <= SAME_CATEGORY_MAX_KM
        return (
            not (nearby and place.categoria == replaced.categoria),
            not (nearby and matches_preferences(place, preferences)),
            place.categoria in other_categories,
            distance,
        )

    return min(eligible, key=rank)


# ---------------------------------------------------------------- cálculos


def calculate_totals(places: list[Place]) -> tuple[float, int]:
    """Custo conhecido e tempo de visita (usado para checar orçamento)."""
    estimated_cost = sum(known_cost(place) or 0 for place in places)
    estimated_minutes = sum(place.duracao_media_min for place in places)
    return estimated_cost, estimated_minutes


def travel_minutes(distance: float, transport: TransportMode | None) -> int | None:
    if transport is None:
        return None
    hours = distance * ROUTE_DETOUR_FACTOR / TRAVEL_SPEED_KMH[transport]
    return round(hours * 60)


def build_stops(
    groups: list[Group],
    origin: Location,
    transport: TransportMode | None = None,
) -> list[ItineraryStop]:
    stops = []
    previous: Location | Place = origin
    for main, justification, extras in groups:
        members = [main, *extras]
        costs = [known_cost(member) for member in members]
        distance = distance_between(previous, main)
        stops.append(
            ItineraryStop(
                place=main,
                same_venue=extras,
                justification=justification,
                estimated_cost=None if None in costs else round(sum(costs), 2),
                visit_minutes=max(member.duracao_media_min for member in members),
                travel_minutes=travel_minutes(distance, transport),
                distance_from_previous_km=round(distance, 2),
            )
        )
        previous = main
    return stops


def summarize(stops: list[ItineraryStop], transport: TransportMode | None = None) -> dict:
    known = [stop.estimated_cost for stop in stops if stop.estimated_cost is not None]
    unknown = [stop.place.nome for stop in stops if stop.estimated_cost is None]
    visit = sum(stop.visit_minutes for stop in stops)
    travel = None if transport is None else sum(stop.travel_minutes or 0 for stop in stops)

    notes = []
    if unknown:
        notes.append(
            f"Sem dados de preço para: {', '.join(unknown)}. "
            "O custo total considera apenas as demais paradas."
        )
    if transport is None:
        notes.append(
            "Tempo de deslocamento não calculado: informe o meio de transporte. "
            "O tempo total considera apenas as visitas."
        )
    else:
        notes.append(
            "Deslocamento estimado a partir da distância e da velocidade média; "
            "pode variar com trânsito, rotas e espera."
        )

    return {
        "estimated_cost": round(sum(known), 2),
        "cost_unknown_stops": len(unknown),
        "visit_minutes": visit,
        "travel_minutes": travel,
        "estimated_minutes": visit + (travel or 0),
        "total_distance_km": round(sum(stop.distance_from_previous_km for stop in stops), 2),
        "transport": transport,
        "notes": notes,
    }
