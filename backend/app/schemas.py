from datetime import date, datetime
from enum import Enum

from pydantic import BaseModel, Field, model_validator


class Location(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)


class PlaceType(str, Enum):
    local_fixo = "local_fixo"
    evento = "evento"


class Environment(str, Enum):
    aberto = "aberto"
    fechado = "fechado"
    misto = "misto"


class CostType(str, Enum):
    gratis = "gratis"
    pago = "pago"
    nao_informado = "nao_informado"


class ScheduleStatus(str, Enum):
    estruturado = "estruturado"
    texto_livre = "texto_livre"
    nao_informado = "nao_informado"


class AccessibilitySeal(str, Enum):
    confirmada = "confirmada"
    parcial = "parcial"
    nao_informada = "nao_informada"


class RampStatus(str, Enum):
    sim = "sim"
    nao = "nao"
    nao_informado = "nao_informado"


class Schedule(BaseModel):
    status: ScheduleStatus
    dias: dict[str, str | None] | None = None
    texto_original: str | None = None


class Accessibility(BaseModel):
    selo: AccessibilitySeal
    tem_rampa: RampStatus
    outros_itens: list[str] = Field(default_factory=list)


class Place(BaseModel):
    id_origem: str = Field(min_length=1)
    fonte: str = Field(min_length=1)
    tipo: PlaceType
    nome: str = Field(min_length=1)
    categoria: str = Field(min_length=1)
    endereco: str = Field(min_length=1)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    ativo: bool
    atualizado_em: datetime
    ambiente: Environment
    custo_tipo: CostType
    duracao_media_min: int = Field(ge=0)
    agenda_evento: dict | None = None
    horario_funcionamento: Schedule
    acessibilidade: Accessibility
    valor_estimado: float | None = Field(default=None, ge=0)
    descricao: str | None = None
    link_origem: str | None = None
    tags_extras: list[str] = Field(default_factory=list)

    @model_validator(mode="after")
    def validate_event_contract(self):
        if self.tipo == PlaceType.evento:
            if not isinstance(self.agenda_evento, dict) or not self.agenda_evento:
                raise ValueError("agenda_evento deve ser preenchida para registros do tipo evento")
        return self


class TransportMode(str, Enum):
    a_pe = "a_pe"
    bicicleta = "bicicleta"
    transporte_publico = "transporte_publico"
    carro = "carro"


class ItineraryRequest(BaseModel):
    location: Location
    date: date
    preferences: list[str] = Field(default_factory=list, max_length=50)
    budget: float = Field(default=100, ge=0)
    accessible: bool = False
    max_stops: int = Field(default=5, ge=1, le=5)
    text: str | None = Field(default=None, max_length=1000)
    feedback_rejeitados: list[str] = Field(default_factory=list, max_length=500)
    feedback_aprovados: list[str] = Field(default_factory=list, max_length=500)
    # Sem meio de transporte, o tempo de deslocamento não é estimado.
    transport: TransportMode | None = None


class ItineraryStop(BaseModel):
    """Formato único de parada, usado na criação e na troca."""

    place: Place
    # Itens no mesmo local contados como esta parada (ex.: o museu onde ocorre o evento).
    same_venue: list[Place] = Field(default_factory=list, max_length=10)
    justification: str | None = Field(default=None, max_length=500)
    # None = sem dados de preço; não é tratado como gratuito.
    estimated_cost: float | None = Field(default=None, ge=0)
    visit_minutes: int = Field(default=0, ge=0)
    # None = meio de transporte não informado.
    travel_minutes: int | None = Field(default=None, ge=0)
    distance_from_previous_km: float = Field(default=0, ge=0)


class SelectionMethod(str, Enum):
    ia = "ia"
    regras = "regras"


class ItinerarySummary(BaseModel):
    itinerary_id: str
    stops: list[ItineraryStop] = Field(default_factory=list, max_length=5)
    # Soma apenas das paradas com preço conhecido; ver cost_unknown_stops.
    estimated_cost: float = Field(default=0, ge=0)
    cost_unknown_stops: int = Field(default=0, ge=0)
    visit_minutes: int = Field(default=0, ge=0)
    travel_minutes: int | None = Field(default=None, ge=0)
    # Visita + deslocamento (quando o deslocamento puder ser estimado).
    estimated_minutes: int = Field(default=0, ge=0)
    total_distance_km: float = Field(default=0, ge=0)
    transport: TransportMode | None = None
    # Avisos honestos ao usuário sobre o que não pôde ser estimado.
    notes: list[str] = Field(default_factory=list)


class ItineraryResponse(ItinerarySummary):
    weather: dict = Field(default_factory=dict)
    selection_method: SelectionMethod = SelectionMethod.regras


class ReplaceStopRequest(BaseModel):
    original_request: ItineraryRequest
    current_stops: list[ItineraryStop] = Field(min_length=1, max_length=5)
    candidates: list[Place] = Field(default_factory=list, max_length=500)
    stop_index: int = Field(ge=0, le=4)
    reason: str | None = Field(default=None, max_length=500)

    @model_validator(mode="after")
    def validate_stop_index(self):
        if self.stop_index >= len(self.current_stops):
            raise ValueError("stop_index não existe na lista current_stops")
        return self


class ReplaceStopResponse(ItinerarySummary):
    replaced_index: int = Field(ge=0, le=4)
