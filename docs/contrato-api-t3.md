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

Cada parada deverá usar um lugar do contrato compartilhado e pode incluir justificativa curta, custo individual e tempo individual.

## `POST /itineraries/{itinerary_id}/stops/{stop_index}/replace`

Entrada:

```json
{"reason": "Não quero visitar este local"}
```

A troca altera somente a posição indicada e mantém as demais paradas sempre que houver candidatos válidos.

## Regras HTTP

- `200`: operação concluída.
- `422`: entrada inválida.
- `404`: roteiro ou parada não encontrada.
- `502`: falha externa de Supabase, tempo ou IA.
- `500`: erro interno sem revelar detalhes.
