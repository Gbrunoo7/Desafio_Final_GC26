import datetime as dt
from datetime import datetime
from enum import Enum

from pydantic import BaseModel, Field, model_validator


class Location(BaseModel):
    """Coordenadas GPS em graus decimais (WGS 84)."""

    latitude: float = Field(ge=-90, le=90, description="Latitude, de -90 a 90.")
    longitude: float = Field(ge=-180, le=180, description="Longitude, de -180 a 180.")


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
    """Local fixo ou evento no contrato de dados compartilhado (docs/contrato-dados.md).

    Registros do tipo `evento` exigem `agenda_evento` preenchida.
    """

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
    """Meio de transporte usado para estimar o tempo de deslocamento."""

    a_pe = "a_pe"
    bicicleta = "bicicleta"
    transporte_publico = "transporte_publico"
    carro = "carro"


class ItineraryRequest(BaseModel):
    """Pedido de roteiro enviado pelo app."""

    location: Location = Field(description="Posição atual do usuário (GPS).")
    date: dt.date = Field(description="Dia do passeio (AAAA-MM-DD). Usado para clima, horário e agenda.")
    preferences: list[str] = Field(
        default_factory=list,
        max_length=50,
        description="Categorias ou tags desejadas (ex.: museu, parque). Dão prioridade, não excluem "
        "outras opções. Se vazio, o backend tenta extraí-las de `text`.",
    )
    budget: float = Field(
        default=100, ge=0, description="Orçamento total do roteiro em reais (soma de todas as paradas)."
    )
    accessible: bool = Field(
        default=False,
        description="Exige acessibilidade: remove lugares sem rampa ou com selo `nao_informada`.",
    )
    max_stops: int = Field(default=5, ge=1, le=5, description="Número máximo de paradas (1 a 5).")
    text: str | None = Field(
        default=None,
        max_length=1000,
        description="Pedido livre do usuário. A voz é transcrita no celular e enviada aqui.",
    )
    feedback_rejeitados: list[str] = Field(
        default_factory=list,
        max_length=500,
        description="`id_origem` marcados como \"Não gostei\". Nunca são sugeridos.",
    )
    feedback_aprovados: list[str] = Field(
        default_factory=list,
        max_length=500,
        description="`id_origem` marcados como \"Gostei\". Usados como contexto pela IA.",
    )
    transport: TransportMode | None = Field(
        default=None,
        description="Meio de transporte. Sem ele, o tempo de deslocamento não é estimado.",
    )


class ItineraryStop(BaseModel):
    """Uma parada do roteiro. Mesmo formato na criação e na troca."""

    place: Place = Field(description="Lugar ou evento principal da parada.")
    same_venue: list[Place] = Field(
        default_factory=list,
        max_length=10,
        description="Itens no mesmo local contados como esta parada (ex.: o museu onde ocorre o evento).",
    )
    justification: str | None = Field(
        default=None, max_length=500, description="Motivo curto da escolha, para exibir ao usuário."
    )
    estimated_cost: float | None = Field(
        default=None,
        ge=0,
        description="Custo estimado em reais. `null` = sem dados de preço (não significa gratuito).",
    )
    visit_minutes: int = Field(default=0, ge=0, description="Tempo médio de visita, em minutos.")
    travel_minutes: int | None = Field(
        default=None,
        ge=0,
        description="Deslocamento estimado desde o ponto anterior. `null` = transporte não informado.",
    )
    distance_from_previous_km: float = Field(
        default=0,
        ge=0,
        description="Distância em linha reta desde o usuário (1ª parada) ou desde a parada anterior.",
    )


class SelectionMethod(str, Enum):
    """Quem escolheu as paradas."""

    ia = "ia"
    regras = "regras"


class ItinerarySummary(BaseModel):
    itinerary_id: str = Field(
        description="Identificador opaco do roteiro. Não representa sessão salva no servidor."
    )
    stops: list[ItineraryStop] = Field(
        default_factory=list, max_length=5, description="Paradas na ordem sugerida."
    )
    estimated_cost: float = Field(
        default=0,
        ge=0,
        description="Soma dos custos conhecidos. Paradas sem preço não entram; ver `cost_unknown_stops`.",
    )
    cost_unknown_stops: int = Field(
        default=0, ge=0, description="Quantidade de paradas sem dados de preço."
    )
    visit_minutes: int = Field(default=0, ge=0, description="Soma dos tempos de visita.")
    travel_minutes: int | None = Field(
        default=None,
        ge=0,
        description="Soma dos deslocamentos. `null` quando o transporte não foi informado.",
    )
    estimated_minutes: int = Field(
        default=0,
        ge=0,
        description="Tempo total: visitas + deslocamento (quando houver estimativa).",
    )
    total_distance_km: float = Field(
        default=0, ge=0, description="Soma das distâncias em linha reta entre os pontos."
    )
    transport: TransportMode | None = Field(
        default=None, description="Meio de transporte considerado nas estimativas."
    )
    notes: list[str] = Field(
        default_factory=list,
        description="Avisos em português, prontos para exibir, sobre o que não pôde ser estimado.",
    )


class ItineraryResponse(ItinerarySummary):
    """Roteiro gerado."""

    weather: dict = Field(
        default_factory=dict,
        description="Previsão do dia (Open-Meteo). `available: false` quando a previsão falhou e o "
        "filtro de chuva não foi aplicado; `outdoor_filtered: true` quando lugares ao ar livre "
        "ficaram de fora por chuva ou tempestade.",
    )
    selection_method: SelectionMethod = Field(
        default=SelectionMethod.regras,
        description="`ia` quando a IA escolheu; `regras` quando não há IA ou a resposta dela foi recusada.",
    )


class ReplaceStopRequest(BaseModel):
    """Troca stateless: o app envia todo o estado necessário."""

    original_request: ItineraryRequest = Field(
        description="O mesmo corpo enviado em `POST /itineraries` (filtros do usuário)."
    )
    current_stops: list[ItineraryStop] = Field(
        min_length=1, max_length=5, description="Paradas exibidas no app, como vieram em `stops`."
    )
    candidates: list[Place] = Field(
        default_factory=list,
        max_length=500,
        description="Opcional. Vazio = o backend busca os lugares ativos na fonte de dados.",
    )
    stop_index: int = Field(
        ge=0, le=4, description="Posição (a partir de 0) da parada a substituir em `current_stops`."
    )
    reason: str | None = Field(
        default=None, max_length=500, description="Motivo informado pelo usuário (opcional)."
    )

    @model_validator(mode="after")
    def validate_stop_index(self):
        if self.stop_index >= len(self.current_stops):
            raise ValueError("stop_index não existe na lista current_stops")
        return self


class ReplaceStopResponse(ItinerarySummary):
    """Roteiro com uma parada substituída; totais recalculados."""

    replaced_index: int = Field(ge=0, le=4, description="Posição que foi substituída.")


class ErrorResponse(BaseModel):
    """Erro controlado da API."""

    detail: str = Field(description="Mensagem em português, sem detalhes internos.")
