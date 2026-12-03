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

## Pendente

- Teste contra o Supabase oficial (após o T2 publicar a tabela).
- Cenários com dados reais limpos, após a EDA do T1.

## Testes de apoio aos roteiros da IA

Os testes realizados após a EDA do T1 deverão cobrir cenários reais com dados limpos: valores de duração, tags, acessibilidade, ambiente e nulos representativos.

## Ferramentas

- `pytest` para testes unitários e integrações isoladas.
- `httpx` para chamadas assíncronas aos provedores.
- `TestClient` do FastAPI para contratos HTTP.
