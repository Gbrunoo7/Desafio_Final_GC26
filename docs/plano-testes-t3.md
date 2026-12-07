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
- Passeio gratuito (orçamento zero) não aceita preço desconhecido, nem `pago` nem `nao_informado`.
- Falha da Open-Meteo gera erro controlado (`WeatherUnavailableError`).
- Restrições do texto: termos de acessibilidade ligam o filtro (sem cair em "preço acessível" ou negação), valores em reais e "sem gastar nada" viram teto de orçamento, e o texto nunca afrouxa os filtros da tela.

## Testes de integração

Todos rodam sem rede: `tests/conftest.py` substitui fonte de dados, clima e IA.

- Fonte de dados disponível: dados válidos retornam um itinerário. ✅
- Fonte indisponível: `502` sem expor detalhes. ✅
- Previsão indisponível: segue sem filtro de chuva (`weather.available = false`). ✅
- IA indisponível, resposta com lugar inventado ou acima do orçamento: roteiro por regras. ✅
- Troca sem `candidates` busca lugares na fonte de dados. ✅
- Supabase: paginação, filtro `ativo=eq.true` e erro HTTP viram `DataSourceError`. ✅
- Supabase: timeout vira `DataSourceError`; `SUPABASE_URL` sem https é recusada (exceto localhost). ✅
- Inativos devolvidos pela fonte (Supabase ou arquivo) são descartados e nunca chegam ao roteiro. ✅
- Troca reiniciada em outro processo continua válida porque recebe o estado no payload. ✅
- Troca de parada respeita restrições ditas no texto original. ✅
- Cliente Gemini: URL e corpo da chamada, chave só no cabeçalho, erro HTTP e resposta sem candidatos (`test_gemini_client.py`). ✅
- Prompt v2 pede de 3 até `max_stops` paradas (ajustado ao número de candidatos). ✅
- Falha da IA configurada gera aviso em `notes`; sem IA configurada, não. ✅
- CORS: preflight e requisição simples recebem `Access-Control-Allow-Origin`. ✅
- Contrato com o app Flutter: payload com `null` explícito, todos os transportes, troca reenviando `stops` como vieram e `detail` nos erros (`test_mobile_contract.py`). ✅
- Sem candidatos, o `404` diz qual filtro esvaziou a lista (não gostei, acessibilidade, chuva, data, orçamento) e cita um filtro anterior que tirou opções que serviriam, como chuva que tirou os parques gratuitos (`test_empty_reason.py`). ✅
- Cliente Gemini: `503` (modelo sobrecarregado) é repetido uma vez se ainda couber no timeout; `429` (cota) não é repetido. ✅
- Dados reais do T1 carregam inteiros (nenhum registro fora do contrato) e passam nos 10 cenários sem violação (`test_validar_roteiros.py`). ✅
- Lista enviada à IA: inclui lugares da categoria pedida mesmo longe, limita cada categoria e completa por distância (`test_ai_shortlist.py`). ✅
- Supabase: chave legada (JWT) vai também como `Bearer`; a nova (`sb_publishable_`/`sb_secret_`) só em `apikey`. ✅

## Validação de qualidade dos roteiros (T1-05)

`backend/scripts/validar_roteiros.py` gera roteiros para 10 cenários (padrão, acessível pela tela e pelo texto, chuva, gratuito pela tela e pelo texto, orçamento baixo, 2 paradas, preferência específica e acessível + chuva + gratuito) com clima simulado, e confere cada parada: ativo, não rejeitado, acessibilidade, ambiente com chuva, horário, agenda, orçamento e totais. Também audita os dados para o T1. Roda no CI via `test_validar_roteiros.py`.

Primeira execução (02/12/2026) encontrou um bug: com orçamento zero, lugar com `custo_tipo = nao_informado` entrava no roteiro. Corrigido: preço desconhecido só entra se ainda houver orçamento. Resultado atual: 10/10 com regras e 10/10 com o Gemini.

## Teste manual com o Gemini real (02/12/2026)

`gemini-2.5-flash`, prompt v2, dados de exemplo. Quatro pedidos (cultural com café; cadeirante com teto de R$ 30; ar livre com crianças sem gastar; teatro e restaurante de carro com 2 paradas): todos escolhidos pela IA, em 1,7 a 2,5 s, com 3 paradas (2 no pedido limitado a 2), respeitando acessibilidade, orçamento e preferências, e com justificativas coerentes.

## Executar

```bash
cd backend
.venv/bin/pytest -q
```

O lado do app tem testes próprios (`cd mobile && flutter test`), executados no job `mobile` do CI.

## Dados reais (07/12/2026)

Coleta real limpa pelo T1: 72 espaços do Mapa da Cultura e 2.094 locais do OSM (consulta Overpass
pelo limite do município). Resultado: **1.642 lugares no contrato** (732 parques e praças, 632
restaurantes, 134 bares, 86 cafés e 58 espaços culturais) e 14 em revisão (coordenadas `0,0` ou
fora de Porto Alegre). Antes das correções do T1 e do T2 desta data, a limpeza aprovava 0 de 152.

- **Regras:** 9 dos 10 cenários geram roteiro, nenhum com violação. O cenário "acessível + chuva +
  gratuito" fica sem lugar porque nenhum lugar coberto tem entrada gratuita confirmada nas fontes.
- **Gemini:** com a lista de candidatos só por distância, a IA recebia apenas praças, cafés e
  restaurantes do centro, e os pedidos de teatro ou museu não eram atendidos. Com a pré-seleção que
  prioriza as preferências e limita 6 lugares por categoria, os 9 cenários possíveis foram escolhidos
  pela IA, sem aviso de preferência ignorada. Falhas pontuais (`503` ou mais de 8 s) caem nas regras,
  com aviso em `notes`.
- **Lacunas na fonte:** 55% dos lugares sem preço (só parques e praças são gratuitos), 89% sem
  acessibilidade comprovada, 71% dos lugares do OSM sem endereço (áreas verdes) e nenhum evento
  vigente no Mapa da Cultura na data da coleta.

## Pendente

- Teste contra o Supabase oficial (depende de o T2 rodar o schema e cadastrar os secrets do pipeline).

## Testes de apoio aos roteiros da IA

Os testes realizados após a EDA do T1 deverão cobrir cenários reais com dados limpos: valores de duração, tags, acessibilidade, ambiente e nulos representativos.

## Ferramentas

- `pytest` para testes unitários e integrações isoladas.
- `httpx` para chamadas assíncronas aos provedores.
- `TestClient` do FastAPI para contratos HTTP.
