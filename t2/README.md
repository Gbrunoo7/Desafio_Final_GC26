# T2 — Coleta e banco

Esta pasta reúne implementações, amostras, testes e documentação relacionados ao T2.
O contrato de dados compartilhado continua em [`docs/contrato-dados.md`](../docs/contrato-dados.md).

## Conteúdo atual

```text
t2/
  collect_mapa_cultura.py
  samples/
    mapa_cultura_porto_alegre.json
  tests/
    test_collect_mapa_cultura.py
  raw/  exportações completas locais, ignoradas pelo Git
```

O coletor do issue [#6 — Coleta de Espaços e Eventos Culturais](https://github.com/Gbrunoo7/Desafio_Final_GC26/issues/6)
consulta a API pública do [Mapas Culturais](https://mapa.cultura.gov.br/). Filtra espaços
por município e UF, consulta suas ocorrências e busca os eventos correspondentes. Os
registros da API são preservados sem normalização, incluindo agenda e acessibilidade.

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

## Testes

```bash
python -m pytest t2/tests -q
```

O coletor usa apenas a biblioteca padrão do Python; os testes usam `pytest`.
