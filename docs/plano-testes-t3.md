# Plano de testes do T3

## Objetivo

Validar filtros rígidos, integração entre serviços, contrato da API e segurança do uso da IA.

## Testes unitários

- `max_stops` limitado de 1 a 5.
- Preferências inválidas são rejeitadas.
- Lugares fechados ou sem acessibilidade exigida são removidos.
- Registros do tipo `evento` são rejeitados sem `agenda_evento` preenchida.
- A troca stateless é aceita sem histórico de roteiros salvo no servidor.
- Duração e orçamento são respeitados.
- IA não recebe nem retorna candidatos fora da lista elegível.
- Troca altera apenas uma parada.
- Cálculo de custo e tempo usa o mesmo esquema da resposta.
- Lugares de ambiente `aberto` são removidos com previsão de chuva, neve ou tempestade.
- Orçamento da troca considera o custo das demais paradas.
- Falha da Open-Meteo gera erro controlado (`WeatherUnavailableError`).

## Testes de integração

- Supabase disponível: dados válidos retornam um itinerário.
- Supabase indisponível: resposta controlada sem expor credenciais.
- Previsão indisponível: API decide usar um fallback explícito.
- IA indisponível: retorno controlado ou estratégia de fallback definida.
- Troca reiniciada em outro processo continua válida porque recebe o estado no payload.

## Testes de apoio aos roteiros da IA

Os testes realizados após a EDA do T1 deverão cobrir cenários reais com dados limpos: valores de duração, tags, acessibilidade, ambiente e nulos representativos.

## Ferramentas

- `pytest` para testes unitários e integrações isoladas.
- `httpx` para chamadas assíncronas aos provedores.
- `TestClient` do FastAPI para contratos HTTP.
