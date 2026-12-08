# Contrato da API — T3

Todas as respostas são JSON. A documentação interativa fica em `/docs` com o backend rodando.

## `GET /health`

Resposta `200`:

```json
{"status": "ok"}
```

## `POST /itineraries`

Gera um roteiro de até 5 paradas.

### Entrada

```json
{
  "location": {"latitude": -30.0346, "longitude": -51.2177},
  "date": "2026-11-28",
  "preferences": ["museu", "parque"],
  "budget": 100.0,
  "accessible": true,
  "max_stops": 5,
  "text": "Quero um passeio cultural tranquilo e um café",
  "feedback_rejeitados": ["mc_espaco_1045"],
  "feedback_aprovados": ["osm_node_ex_13"],
  "transport": "a_pe"
}
```

| Campo | Obrigatório | Observação |
|---|---|---|
| `location` | sim | GPS do usuário. |
| `date` | sim | Dia do passeio (`AAAA-MM-DD`). |
| `preferences` | não | Categorias ou tags. Se vazio, o backend tenta extraí-las de `text`. |
| `budget` | não (100) | Orçamento **total** do roteiro. |
| `accessible` | não (false) | Exige acessibilidade: remove `tem_rampa = nao` e `selo = nao_informada`. |
| `max_stops` | não (5) | Entre 1 e 5. |
| `text` | não | Pedido livre; a voz é transcrita no celular e enviada aqui. Restrições citadas nele só **apertam** os filtros: "cadeirante", "rampa" etc. ligam `accessible`; "até R$ 50" ou "sem gastar nada" baixam `budget`. O ajuste aparece em `notes`. |
| `feedback_rejeitados` | não | IDs marcados "Não gostei"; viram filtro rígido. |
| `feedback_aprovados` | não | IDs marcados "Gostei"; entram como contexto para a IA. |
| `transport` | não | `a_pe`, `bicicleta`, `transporte_publico` ou `carro`. Sem ele, o deslocamento não é estimado. |

### Resposta `200`

```json
{
  "itinerary_id": "7f6c…",
  "selection_method": "regras",
  "weather": {
    "available": true,
    "date": "2026-11-28",
    "weather_code": 51,
    "temperature_max": 28.0,
    "temperature_min": 17.6,
    "precipitation_probability_max": 24,
    "outdoor_filtered": false
  },
  "stops": [
    {
      "place": { "...": "Exposição Exemplo no MARGS (objeto completo do contrato)" },
      "same_venue": [ { "...": "Museu de Arte do Rio Grande do Sul (MARGS)" } ],
      "justification": "Combina com o que você pediu. Tem entrada gratuita.",
      "estimated_cost": 0.0,
      "visit_minutes": 90,
      "travel_minutes": 4,
      "distance_from_previous_km": 0.22
    },
    {
      "place": { "...": "Mercado Público de Porto Alegre" },
      "same_venue": [],
      "justification": "Combina com o que você pediu. Preço não informado.",
      "estimated_cost": null,
      "visit_minutes": 60,
      "travel_minutes": 30,
      "distance_from_previous_km": 1.71
    }
  ],
  "estimated_cost": 75.0,
  "cost_unknown_stops": 1,
  "visit_minutes": 340,
  "travel_minutes": 54,
  "estimated_minutes": 394,
  "total_distance_km": 3.22,
  "transport": "a_pe",
  "notes": [
    "Sem dados de preço para: Mercado Público de Porto Alegre. O custo total considera apenas as demais paradas.",
    "Deslocamento estimado a partir da distância e da velocidade média; pode variar com trânsito, rotas e espera."
  ]
}
```

- `selection_method`: `ia` quando a IA escolheu; `regras` quando não há IA configurada ou a resposta dela foi rejeitada.
- `weather.available = false` quando a Open-Meteo falhou; nesse caso o filtro de chuva não é aplicado.
- `weather.outdoor_filtered = true` quando os lugares ao ar livre saíram do roteiro: chuva a partir de 50% ou tempestade (códigos 95-99) com qualquer probabilidade. O app usa esse campo para mostrar o aviso de chuva, em vez de refazer a regra.
- **Mínimo de 3 paradas com IA:** se a IA devolver menos (ex.: lê "museu e café" ao pé da letra), as regras completam até 3, perto da última parada e dentro do orçamento. Com `max_stops` menor que 3, vale o `max_stops`.
- **Mesmo local:** um evento a até 50 m de outro item escolhido vira uma parada só. O evento é o `place` e os demais vão em `same_venue`. Tempo de visita = o maior entre eles.
- **Custo honesto:** `estimated_cost` da parada é `null` quando não há dados de preço (nunca é tratado como gratuito). O total soma só os preços conhecidos e `cost_unknown_stops` diz quantas paradas ficaram de fora. O app deve exibir isso (ex.: "R$ 75 + 1 local sem preço informado").
- **Tempo:** `visit_minutes` soma as visitas. `travel_minutes` só é calculado com `transport` (distância em linha reta × 1,3, na velocidade média do meio). `estimated_minutes` = visita + deslocamento, quando houver.
- `notes`: avisos em português prontos para exibir: o que não pôde ser estimado, restrições lidas do texto e, se a IA estava configurada mas falhou, que o roteiro foi montado pelas regras (`selection_method: "regras"`).
- `distance_from_previous_km`: linha reta desde o usuário (1ª parada) ou desde a parada anterior.

## `POST /itineraries/stops/replace`

Troca uma parada. Operação **stateless**: o servidor não guarda roteiros; o app envia o estado.

### Entrada

```json
{
  "original_request": { "...": "o mesmo corpo enviado em POST /itineraries" },
  "current_stops": [ { "place": { "...": "..." }, "same_venue": [], "justification": "..." } ],
  "candidates": [],
  "stop_index": 0,
  "reason": "Não quero visitar este local"
}
```

- `current_stops`: as paradas exibidas no app, no mesmo formato de `stops` da resposta acima.
- `candidates`: opcional. Vazio = o backend busca os lugares ativos na fonte de dados.

### Regras

- Aplica os mesmos filtros rígidos da criação (incluindo clima) e remove lugares já presentes no roteiro ou no mesmo local de uma parada mantida.
- Orçamento disponível = `budget` − custo das demais paradas.
- Prioriza quem combina com `preferences` e, depois, o mais próximo da parada substituída.
- Só a posição `stop_index` muda; distâncias e totais são recalculados.

### Resposta `200`

```json
{
  "itinerary_id": "string",
  "stops": [ "... mesmo formato de stops da criação ..." ],
  "replaced_index": 0,
  "estimated_cost": 0.0,
  "cost_unknown_stops": 0,
  "visit_minutes": 0,
  "travel_minutes": null,
  "estimated_minutes": 0,
  "total_distance_km": 0.0,
  "transport": null,
  "notes": []
}
```

Rota de compatibilidade, com o mesmo corpo (devolve o `itinerary_id` da URL):

```text
POST /itineraries/{itinerary_id}/stops/{stop_index}/replace
```

## Códigos HTTP

| Código | Quando |
|---|---|
| `200` | Sucesso. |
| `404` | Nenhum lugar elegível para os filtros (criação ou troca). |
| `422` | Entrada inválida (índice inexistente, evento sem agenda, `stop_index` da URL diferente do corpo…). |
| `502` | Fonte de dados (Supabase/arquivo) indisponível. Sem detalhes internos. |
| `500` | Erro inesperado: `{"detail": "erro interno"}`. |

Falhas da Open-Meteo ou da IA **não** geram erro: o backend segue sem filtro de clima ou monta o roteiro por regras.

## Cliente mobile (T4)

O app Flutter ([`mobile/lib/services/api_service.dart`](../mobile/lib/services/api_service.dart)) usa apenas `GET /health`, `POST /itineraries` e `POST /itineraries/stops/replace`; a rota de compatibilidade não é chamada pelo app.

- Campos opcionais da entrada (`text`, `transport`, `reason`) são enviados como `null` explícito.
- Na troca, o app envia `candidates: []` e reenvia em `current_stops` as paradas exatamente como recebeu em `stops`.
- Em erro, o app exibe o campo `detail`; por isso a mensagem deve continuar em português e sem detalhes internos.

Esse formato é verificado em `backend/tests/test_mobile_contract.py`. Qualquer mudança de campo nesta API precisa ser refletida em `mobile/lib/models/`.
