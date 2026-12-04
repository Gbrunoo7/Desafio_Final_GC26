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
- [ ] Upsert por `(fonte, id_origem)` e inativação de eventos vencidos.
- [ ] Ligar coleta → limpeza (T1) → upsert no [pipeline diário](../.github/workflows/pipeline-dados.yml).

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

O coletor Overpass usa por padrão o recorte bounding box de Porto Alegre `(-30.2576,-51.3000,-29.9050,-51.0100)`. A consulta usa `node` para amenidades de alimentação:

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

Quando o Overpass público está indisponível ou sobrecarregado, o coletor usa automaticamente o fallback Nominatim da API oficial do OpenStreetMap, deduplica os resultados por tipo e ID OSM e registra a fonte efetiva nos metadados. Na validação realizada em 4 de dezembro de 2026, a extração fallback retornou 80 locais dentro do bbox de Porto Alegre.

## Testes

```bash
python -m pytest t2/tests -q
```

O coletor usa apenas a biblioteca padrão do Python; os testes usam `pytest`.
