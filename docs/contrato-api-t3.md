# Contrato inicial da API — T3

## `GET /health`

Resposta `200`:

```json
{"status": "ok"}
```

## `POST /itineraries`

Entrada:

```json
{
  "location": {"latitude": -30.0346, "longitude": -51.2177},
  "date": "2026-11-21",
  "preferences": ["museu", "parque"],
  "budget": 100.0,
  "accessible": true,
  "max_stops": 5,
  "text": "Quero um passeio cultural tranquilo",
  "feedback_rejeitados": ["mc_espaco_1045"]
}
```

A voz é convertida no celular e enviada como texto. Feedbacks não são enviados como recomendação direta da IA, mas como filtros locais no backend.

Resposta esperada:

```json
{
  "itinerary_id": "string",
  "weather": {},
  "stops": [],
  "estimated_cost": 0.0,
  "estimated_minutes": 0
}
```

## `POST /itineraries/stops/replace`

Operação stateless: o servidor não consulta nem salva o roteiro anterior. A aplicação envia o estado necessário na própria requisição.

Entrada:

```json
{
  "original_request": {
    "location": {"latitude": -30.0346, "longitude": -51.2177},
    "date": "2026-11-21",
    "preferences": ["museu", "parque"],
    "budget": 100.0,
    "accessible": true,
    "max_stops": 5,
    "text": "Quero um passeio cultural tranquilo",
    "feedback_rejeitados": ["mc_espaco_1045"]
  },
  "current_stops": [],
  "candidates": [],
  "stop_index": 0,
  "reason": "Não quero visitar este local"
}
```

`current_stops` contém os lugares atualmente exibidos no aplicativo. `candidates` pode conter o pool elegível obtido pelo backend ou fornecido em integrações isoladas. O servidor troca somente `stop_index` e aplica os filtros rígidos:

- remove inativos, rejeitados e lugares que já estão no roteiro;
- respeita acessibilidade (`tem_rampa = nao` ou `selo = nao_informada` são removidos quando `accessible = true`);
- remove lugares fechados no dia de `date` quando o horário é `estruturado`;
- respeita o orçamento **total**: `budget` menos o custo das demais paradas; pagos sem valor só entram se ainda houver orçamento;
- entre os elegíveis, escolhe o mais próximo da parada substituída.

Resposta `200`:

```json
{
  "itinerary_id": "string",
  "stops": [],
  "replaced_index": 0
}
```

O identificador é opaco e não representa uma sessão persistida. Também é aceito por compatibilidade:

```text
POST /itineraries/{itinerary_id}/stops/{stop_index}/replace
```

Essa rota usa o mesmo corpo stateless e não exige que o servidor tenha criado ou armazenado o roteiro indicado pelo identificador.

## Regras HTTP

- `200`: operação concluída.
- `422`: entrada inválida, inclusive agenda ausente em evento ou índice inexistente.
- `404`: não existe candidato elegível para a substituição.
- `502`: falha externa de Supabase, tempo ou IA.
- `500`: erro interno sem revelar detalhes.
