# T1 — Limpeza, padronização e EDA

Transforma o JSON bruto coletado pelo T2 em registros no [contrato de dados](../docs/contrato-dados.md).

## Estrutura

```text
t1/
  requirements.txt  dependências do ambiente de análise
  notebooks/   EDA inicial (dados brutos) e EDA final (dados limpos)
  tests/       testes das regras de limpeza (pytest)
  processed/   registros normalizados e pendentes de revisão
  reports/     métricas, lacunas e gráficos da EDA
```

O normalizador compartilhado está em [`notebooks/limpeza.py`](notebooks/limpeza.py) e pode ser
executado diretamente pela linha de comando.

## Ambiente Python e Jupyter

Na raiz do repositório, crie o ambiente dedicado do T1 e instale as dependências:

```powershell
py -3.11 -m venv t1\.venv
t1\.venv\Scripts\python.exe -m pip install --upgrade pip
t1\.venv\Scripts\python.exe -m pip install -r t1\requirements.txt
t1\.venv\Scripts\python.exe -m ipykernel install --sys-prefix --name t1 --display-name "Python (T1)"
t1\.venv\Scripts\python.exe -m notebook t1\notebooks\eda_final.ipynb
```

No VS Code, selecione `t1\.venv\Scripts\python.exe` como kernel do notebook. Para executar
os testes do T1:

```powershell
t1\.venv\Scripts\python.exe -m pytest t1\tests -q
```

## Entradas

- Mapa da Cultura: `t2/raw/mapa_cultura_porto_alegre.json` (gerado por `python t2/collect_mapa_cultura.py`)
  ou a amostra em [`t2/samples/`](../t2/samples/).
- Overpass/OpenStreetMap: `t2/raw/openstreetmap_porto_alegre.json` (gerado por
  `python t2/collect_overpass.py`); a amostra de 40 registros pode ser usada como fallback.

A EDA inicial prioriza os arquivos em `t2/raw/` e recorre às amostras se os arquivos brutos
não existirem. A coleta OSM é opcional para a análise.

## Regras de limpeza

- Remover duplicados.
- Descartar registros sem nome ou coordenadas válidas.
- Limpar HTML dos textos.
- Padronizar `ambiente`, `acessibilidade.selo`, `acessibilidade.tem_rampa`, `custo_tipo` e `duracao_media_min`.
- Preencher ausências sem inventar fatos (usar `nao_informado`/`nao_informada`).
- `ambiente` é obrigatório e não tem valor "não informado". Sem evidência na fonte, ele vem da
  categoria (parque/praça → `aberto`; museu, teatro, cinema, biblioteca, café, restaurante, bar →
  `fechado`; demais → `misto`), com a tag `ambiente_inferido=categoria`.
- Parques e praças sem informação de preço viram `gratis` (espaço público), com a tag
  `custo_inferido=espaco_publico`. Uma tarifa explícita na fonte (`fee=yes`) prevalece.
- Categoria do Mapa da Cultura: tipo do espaço, depois áreas de atuação; sem correspondência,
  `espaco cultural`. No OSM vale a primeira tag com categoria conhecida.
- Endereço do OSM: tags `addr:*`, ou `display_name` quando a coleta veio do fallback Nominatim.
- Registros com coordenadas fora da cidade coletada (ex.: `0,0`) vão para revisão.
- Áreas do OSM (parques, praças) usam as coordenadas de `center`. Sem endereço na fonte, o campo
  recebe "Endereço não informado", com a tag `endereco=nao_informado_na_fonte`: o mapa e a
  navegação usam as coordenadas.
- Informações extras úteis vão para `tags_extras`.
- Eventos exigem `agenda_evento` preenchida.

## EDA

- **Antes:** lacunas de acessibilidade, horários, preços, coordenadas e duplicados no bruto.
- **Depois:** mesmas métricas após a limpeza, mostrando o ganho de qualidade.
- A execução de `notebooks/eda_inicial.py` gera em `t1/reports/` os CSVs de validação,
  lacunas, motivos de revisão, volume bruto versus contrato e cobertura de campos críticos,
  além do gráfico `diagnostico_qualidade.png` e do relatório `integridade_contrato.csv`.
- O notebook `notebooks/eda_final.ipynb` reutiliza essa análise e grava sua execução isolada em
  `t1/processed/eda_final/` e `t1/reports/eda_final/`, sem sobrescrever as saídas anteriores.
- A cobertura compara apenas evidências presentes na fonte com valores preservados na
  normalização; campos sem evidência não são preenchidos por inferência. Locais sem ambiente
  comprovado permanecem em revisão do contrato.
- Ao concluir, apoiar o T3 com cenários reais para os testes dos roteiros da IA.

## Validar os roteiros com os dados limpos (T1-05)

Com o JSON limpo no formato do contrato, rode na pasta `backend/`:

```bash
.venv/bin/python -m scripts.validar_roteiros --dados ../caminho/lugares_limpos.json
.venv/bin/python -m scripts.validar_roteiros --dados ../caminho/lugares_limpos.json --ia   # com o Gemini
```

O script simula 10 perfis (acessível, chuva, gratuito, orçamento baixo, pouco tempo...), confere as regras em cada roteiro e lista, em **Dados (para o T1)**, o que vale revisar na padronização: durações improváveis, coordenadas fora de Porto Alegre, preços e acessibilidade sem informação, eventos sem datas e a distribuição de categorias.
