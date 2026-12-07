# T2 — Coleta e banco

Esta pasta reúne implementações, amostras, testes e documentação relacionados ao T2.
O contrato de dados compartilhado continua em [`docs/contrato-dados.md`](../docs/contrato-dados.md).

## Conteúdo

```text
t2/
  collect_mapa_cultura.py   coletor do Mapa da Cultura (pronto)
  collect_overpass.py       coletor do Overpass/OSM (pronto)
  supabase/schema.sql       tabela `lugares` com as travas do contrato
  samples/                  amostra pequena para o T1
  tests/                    testes do coletor
  raw/                      exportações completas locais, ignoradas pelo Git
```

## Pendências do T2

- [x] Coleta do Mapa da Cultura.
- [x] Schema do Supabase com travas de contrato.
- [x] Coleta do Overpass/OpenStreetMap (cafeterias, parques, restaurantes, lazer).
- [x] Upsert por `(fonte, id_origem)` e inativação de eventos vencidos ([`upsert_supabase.py`](upsert_supabase.py)).
- [x] Ligar coleta → limpeza (T1) → upsert no [pipeline diário](../.github/workflows/pipeline-dados.yml).
- [ ] Rodar `supabase/schema.sql` no projeto oficial e cadastrar os secrets `SUPABASE_URL` e
  `SUPABASE_SERVICE_ROLE_KEY` no GitHub (sem eles, o pipeline coleta e limpa, mas pula o upsert).
  Passo a passo em [`docs/guia-supabase.md`](../docs/guia-supabase.md).

## Banco

Execute [`supabase/schema.sql`](./supabase/schema.sql) no SQL Editor do Supabase. O backend lê
com a chave `anon` apenas registros ativos (RLS); o pipeline grava com a `service_role`, que deve
ficar só nos secrets do GitHub (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`).

O coletor do issue [#6 — Coleta de Espaços e Eventos Culturais](https://github.com/Gbrunoo7/Desafio_Final_GC26/issues/6)
consulta a API pública do [Mapas Culturais](https://mapa.cultura.gov.br/). Filtra espaços
por município e UF, consulta suas ocorrências e busca os eventos correspondentes. Os
registros da API são preservados sem normalização, incluindo agenda e acessibilidade.
A extração inclui apenas ocorrências de hoje ou futuras (considerando Porto Alegre em
UTC-03:00), além de séries recorrentes ainda vigentes; eventos são buscados somente quando
há uma ocorrência incluída.

## Executar

Na raiz do repositório:

```bash
python t2/collect_mapa_cultura.py
```

Por padrão, salva a coleta completa em `t2/raw/mapa_cultura_porto_alegre.json`. Esse
diretório está no `.gitignore` para não incluir dumps completos em commits. O conteúdo é
um payload bruto da API; revise-o antes de compartilhar fora da equipe.

É possível configurar cidade, UF, URL da API e caminho de saída. Para ver todas as opções:

```bash
python t2/collect_mapa_cultura.py --help
```

A [amostra de Porto Alegre](./samples/mapa_cultura_porto_alegre.json) contém poucos
registros brutos para a análise inicial do T1. Ela não é uma exportação completa.

O coletor Overpass usa por padrão o **limite oficial do município** (relação administrativa
`admin_level=8`). O bounding box `(-30.2576,-51.3000,-29.9050,-51.0100)` inclui parte de Canoas e
de outras cidades vizinhas, então fica só para o fallback Nominatim e para quem passar `--bbox`.
O metadado `recorte` diz qual foi usado. A consulta tenta o `overpass-api.de` e depois o
`overpass.kumi.systems`, com até 90 s por pedido: em horário de fila a resposta leva cerca de 1
minuto, e o limite antigo de 30 s fazia a coleta cair no Nominatim sem necessidade. A consulta usa `node` para amenidades de alimentação:

- `amenity=restaurant`
- `amenity=cafe`
- `amenity=fast_food`
- `amenity=food_court`
- `amenity=bar`
- `amenity=pub`

Também consulta parques, jardins, playgrounds, áreas de piquenique e reservas naturais. Os elementos brutos e a query utilizada são preservados nos metadados.

```bash
python t2/collect_overpass.py
```

Por padrão, salva em `t2/raw/openstreetmap_porto_alegre.json`. Um recorte personalizado pode ser informado com `--bbox sul,oeste,norte,leste`.

Quando o Overpass público está indisponível ou sobrecarregado, o coletor usa automaticamente o fallback Nominatim da API oficial do OpenStreetMap, deduplica os resultados por tipo e ID OSM e registra a fonte efetiva nos metadados. O fallback guarda a tag OSM real de cada resultado (`category`/`type` do Nominatim) e descarta o que não está entre os tipos da consulta Overpass. Antes, a busca por "park" trazia estacionamentos ("Safe Park", "Estacionamento Tchê Park") marcados como parque. Em 7 de dezembro de 2026, com o Overpass respondendo HTTP 502, o fallback retornou 114 locais (cafés, restaurantes, bares, pubs, lanchonetes e parques).

## Upsert no Supabase

```bash
python t2/upsert_supabase.py --dry-run   # só conta o que seria enviado
SUPABASE_URL=... SUPABASE_SERVICE_ROLE_KEY=... python t2/upsert_supabase.py
```

Lê `t1/processed/lugares_padronizados.json`, mantém só as colunas do contrato, grava
`atualizado_em` com o horário da sincronização e faz upsert em lotes por `(fonte, id_origem)`.
Eventos com fim (ou início, sem fim) no passado vão com `ativo = false`, e os que já estão no banco
e venceram desde a última execução também são inativados.

## Testes

```bash
python -m pytest t2/tests -q
```

O coletor usa apenas a biblioteca padrão do Python; os testes usam `pytest`.
