from datetime import date, datetime
from enum import Enum

from pydantic import BaseModel, Field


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
    id_origem: str
    fonte: str
    tipo: PlaceType
    nome: str
    categoria: str
    endereco: str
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


class ItineraryRequest(BaseModel):
    location: Location
    date: date
    preferences: list[str] = Field(default_factory=list)
    budget: float = Field(default=100, ge=0)
    accessible: bool = False
    max_stops: int = Field(default=5, ge=1, le=5)
    text: str | None = Field(default=None, max_length=1000)
    feedback_rejeitados: list[str] = Field(default_factory=list)
