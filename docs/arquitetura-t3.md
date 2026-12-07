# Arquitetura do T3 — Backend e IA

## Objetivo

O T3 expõe uma API FastAPI que gera itinerários hiperpersonalizados a partir de dados já coletados e normalizados pelo T2, perfil enviado pelo aplicativo Flutter e previsão atual da Open-Meteo.

## Responsabilidades

- Validar entrada e dados recebidos com Pydantic.
- Ler locais ativos e eventos válidos no Supabase.
- Consultar Open-Meteo no momento da solicitação.
- Aplicar filtros rígidos antes de usar IA.
- Permitir apenas candidatos elegíveis ao modelo de linguagem.
- Validar que a IA retornou IDs existentes e até cinco paradas.
- Calcular custo e tempo estimados.
- Trocar apenas uma parada solicitada pelo usuário a partir do estado enviado na requisição.
- Não persistir sessões ou roteiros para viabilizar a troca.

O backend não coleta APIs de dados, não atualiza eventos vencidos e não consulta banco diretamente no aplicativo mobile.

## Estrutura

| Arquivo | Responsabilidade |
|---|---|
| `app/main.py` | Rotas HTTP, dependências injetáveis e tratamento de erros (404/502/500). |
| `app/schemas.py` | Contrato dos lugares (`Place`) e da API (`ItineraryStop` é o formato único de parada). |
| `app/config.py` | Variáveis de ambiente (`DATA_SOURCE`, Supabase, Open-Meteo, IA). |
| `app/errors.py` | `DataSourceError`. |
| `app/services/places.py` | Escolhe a fonte (Supabase ou arquivo local) e valida cada registro; inválidos são descartados. |
| `app/services/supabase.py` | Leitura paginada da tabela `lugares` (só ativos) pela API REST. |
| `app/services/weather.py` | Previsão diária da Open-Meteo com timeout e erro controlado. |
| `app/services/itinerary.py` | Filtros rígidos, preferências a partir do texto, roteiro por regras, troca e cálculos. |
| `app/services/ai.py` | Prompt, ponto de integração do provedor de LLM, parsing e validação da resposta. |
| `app/services/planner.py` | Orquestra o fluxo em tempo real e os fallbacks. |
| `tests/` | Testes sem rede: `conftest.py` substitui banco, clima e IA por versões falsas. |

### Fonte de dados

`DATA_SOURCE=auto` usa o Supabase quando `SUPABASE_URL` está definido e, caso contrário, os dados
reais limpos pelo T1 em [`t1/processed/lugares_padronizados.json`](../t1/processed/lugares_padronizados.json).
Isso permite desenvolver e demonstrar o backend antes de o banco oficial estar pronto. O arquivo
pequeno [`data/lugares_exemplo.json`](../data/lugares_exemplo.json) continua disponível via `LOCAL_DATA_PATH`.

## Dois fluxos

### Segundo plano

O GitHub Actions executa o pipeline criado pelos T1/T2: coleta Mapa da Cultura e Overpass, limpa dados, padroniza os enums, faz upsert no Supabase e inativa eventos vencidos.

### Tempo real

1. O Flutter captura voz, texto ou seleção rápida.
2. O aplicativo envia texto, coordenadas GPS e feedback local.
3. Restrições citadas no texto (acessibilidade, teto de gasto ou "sem gastar nada") são aplicadas ao pedido; elas só restringem, nunca afrouxam os filtros da tela.
4. O backend lê os lugares ativos (Supabase ou arquivo local) e valida cada um contra o contrato.
5. O backend consulta a previsão da Open-Meteo. Há chuva quando a probabilidade máxima do dia é ≥ 50% (ou, sem probabilidade, pelo código do tempo); tempestade conta sempre. Se a consulta falhar, segue sem o filtro de chuva.
6. Filtros rígidos removem: inativos, rejeitados, sem acessibilidade exigida, ao ar livre com chuva, fechados no dia, eventos fora da agenda e acima do orçamento.
7. Com IA configurada: os 30 candidatos mais próximos vão no prompt ([`prompts/itinerario_v2.md`](../prompts/itinerario_v2.md)); a IA escolhe e ordena de 3 até `max_stops` paradas (menos só se orçamento ou candidatos não permitirem) e justifica.
8. O backend valida a resposta (IDs existentes, sem repetição, limite de paradas e orçamento). Se for rejeitada, ou se não houver IA, o roteiro é montado por regras; quando a IA estava configurada mas falhou, um aviso vai em `notes`.
9. Eventos a até 50 m de outro item escolhido são agrupados numa parada só (o evento é o principal).
10. O backend calcula custo, tempo e distâncias e devolve o JSON com avisos (`notes`).

### Honestidade nas estimativas

- Preço desconhecido (`valor_estimado` nulo e `custo_tipo` diferente de `gratis`) não vira zero: a parada vai com `estimated_cost: null` e o total informa quantas ficaram sem preço.
- O deslocamento só é estimado quando o usuário informa o meio de transporte; caso contrário, o tempo total é apenas o de visita e a resposta avisa.

### Roteiro por regras (fallback)

Escolha gulosa a partir da posição do usuário: a cada passo, a parada elegível mais próxima,
com penalidade para categoria repetida e bônus para quem combina com as preferências, sem
ultrapassar o orçamento total. Preferências vêm de `preferences` ou são extraídas de `text`.

### Troca stateless

1. O Flutter envia os filtros originais, as paradas atuais e o índice a substituir.
2. Se `candidates` vier vazio, o backend busca os lugares ativos na fonte de dados.
3. O backend aplica os filtros rígidos (com clima e orçamento restante) e exclui os lugares já no roteiro.
4. Escolhe a substituta que combina com as preferências e está mais perto da parada trocada.
5. O backend substitui somente a posição informada e recalcula distâncias e totais.
6. Nenhum roteiro anterior precisa existir no servidor ou sobreviver a reinicializações.

## Endpoints

- `GET /health`: estado da API.
- `POST /itineraries`: gera um roteiro.
- `POST /itineraries/stops/replace`: troca uma parada sem estado persistido.
- `POST /itineraries/{itinerary_id}/stops/{stop_index}/replace`: alias compatível que recebe o mesmo payload stateless.

## Integrações externas

- Supabase: fonte dos dados oficiais (sem ele, o arquivo limpo pelo T1).
- Open-Meteo: clima em tempo real.
- API de LLM: interpretação e seleção controlada.

Não são chamados pelo Flutter.

## Segurança do uso da IA

A IA não pode criar candidatos, URLs ou coordenadas. Ela recebe apenas lugares aprovados pelos filtros. A resposta é validada e rejeitada caso contenha um lugar não elegível, repetido, mais paradas que o pedido, custo acima do orçamento ou formato inválido; nesse caso vale o roteiro por regras.

O texto do usuário é inserido no prompt numa única passada de substituição, então marcadores como `{candidates}` digitados por ele não são expandidos.

## Provedor de LLM

Google Gemini (`GeminiClient` em `app/services/ai.py`), chamado pela API REST `generateContent`
com resposta em JSON (`responseMimeType: application/json`). Configuração por ambiente:

| Variável | Padrão | Uso |
|---|---|---|
| `AI_API_KEY` | vazio | Chave do Google AI Studio. Vazia = sem IA, roteiro por regras. Vai no cabeçalho `x-goog-api-key`, nunca na URL. |
| `AI_MODEL` | `gemini-2.5-flash` | Modelo usado. |
| `AI_THINKING_BUDGET` | `0` | Desliga o raciocínio interno do modelo (respostas mais rápidas). Vazio = padrão do modelo. |
| `AI_TIMEOUT_SECONDS` | `8` | Cabe no timeout de 15 s do app junto com o clima (5 s). |

Erro HTTP, timeout, cota esgotada ou resposta bloqueada viram `AIUnavailableError`, e o roteiro é
montado por regras. Para trocar de provedor, basta outra classe com
`async def complete(self, prompt: str) -> str` devolvida em `get_llm_client()`.

## Publicação

Render, plano gratuito, descrito em [`render.yaml`](../render.yaml): `rootDir: backend`,
`uvicorn` na porta `$PORT` e healthcheck em `/health`. Segredos (`SUPABASE_*`, `AI_API_KEY`) ficam
só no painel do Render. O CORS é controlado por `CORS_ORIGINS` (padrão `*`, porque o app nativo
não depende de CORS e a API não usa cookies).

## Decisões para evitar complexidade

- Um único serviço FastAPI.
- Nenhum microserviço ou fila nesta fase.
- Nenhum cache persistente sem necessidade comprovada.
- Nenhuma persistência de sessão ou roteiro para troca.
- Nenhuma abstração genérica de banco.
- Variáveis de ambiente como configuração única.
