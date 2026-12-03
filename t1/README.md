# T1 — Limpeza, padronização e EDA

Transforma o JSON bruto coletado pelo T2 em registros no [contrato de dados](../docs/contrato-dados.md).

## Estrutura

```text
t1/
  notebooks/   EDA inicial (dados brutos) e EDA final (dados limpos)
  tests/       testes das regras de limpeza (pytest)
```

O módulo de limpeza (`t1/limpeza.py`, a criar) é importado pelo pipeline diário em
[`.github/workflows/pipeline-dados.yml`](../.github/workflows/pipeline-dados.yml).

## Entradas

- Mapa da Cultura: `t2/raw/mapa_cultura_porto_alegre.json` (gerado por `python t2/collect_mapa_cultura.py`)
  ou a amostra em [`t2/samples/`](../t2/samples/).
- Overpass/OpenStreetMap: coletor do T2, a criar.

## Regras de limpeza

- Remover duplicados.
- Descartar registros sem nome ou coordenadas válidas.
- Limpar HTML dos textos.
- Padronizar `ambiente`, `acessibilidade.selo`, `acessibilidade.tem_rampa`, `custo_tipo` e `duracao_media_min`.
- Preencher ausências sem inventar fatos (usar `nao_informado`/`nao_informada`).
- Informações extras úteis vão para `tags_extras`.
- Eventos exigem `agenda_evento` preenchida.

## EDA

- **Antes:** lacunas de acessibilidade, horários, preços, coordenadas e duplicados no bruto.
- **Depois:** mesmas métricas após a limpeza, mostrando o ganho de qualidade.
- Ao concluir, apoiar o T3 com cenários reais para os testes dos roteiros da IA.

## Validar os roteiros com os dados limpos (T1-05)

Com o JSON limpo no formato do contrato, rode na pasta `backend/`:

```bash
.venv/bin/python -m scripts.validar_roteiros --dados ../caminho/lugares_limpos.json
.venv/bin/python -m scripts.validar_roteiros --dados ../caminho/lugares_limpos.json --ia   # com o Gemini
```

O script simula 10 perfis (acessível, chuva, gratuito, orçamento baixo, pouco tempo...), confere as regras em cada roteiro e lista, em **Dados (para o T1)**, o que vale revisar na padronização: durações improváveis, coordenadas fora de Porto Alegre, preços e acessibilidade sem informação, eventos sem datas e a distribuição de categorias.
