<h1 align="center"> <span style="color:blue">DESAFIO FINAL GC 26</span> - NotebookForense</h1>

<p align="left-center">
  <img src="./assets/iadados.png" width="250">
  <img src="./assets/caldeira.png" width="200">
</p>

## 👥 Equipe WANG's

<table align="left-center">
  <tr>
  <td align="center">
      <img src="./assets/adrielly.jpg" width="120"><br>
      <b>Adrielly Araújo</b><br>
      <sub>IA e Dados</sub>
      
  <td align="center">
      <img src="./assets/gabriel.jpg" width="120"><br>
      <b>Gabriel Bruno</b><br>
      <sub>IA e Dados</sub>
  
  <td align="center">
      <img src="./assets/gabriela.jpg" width="120"><br>
      <b>Gabriela Mattos</b><br>
      <sub>IA e Dados</sub>
    
  <td align="center">
      <img src="./assets/nickolas.jpg" width="120"><br>
      <b>Nickolas Matheus</b><br>
      <sub>IA e Dados</sub>
    
  <td align="center">
      <img src="./assets/wesley.jpg" width="120"><br>
      <b>Wesley Stark</b><br>
      <sub>IA e Dados</sub>
    </td>
  </tr>
</table>

# Desafio GC Gerdau App

# IN PROGRESS


# MVP — Itinerários Personalizados

Solução hiperpersonalizada para descoberta e combinação de eventos e locais de lazer, criando roteiros acessíveis de até cinco paradas sem sobrecarregar o usuário no planejamento.

## Integrantes

- Adrielly Santos de Araújo
- Gabriel Bruno Oliveira
- Nickolas Matheus
- Gabriela Fagundes de Mattos
- Wesley Stark Ferreira

## Problema e solução

**Pergunta essencial:** como facilitar a descoberta e combinação de eventos e locais de lazer de forma personalizada e acessível?

O MVP usa perfil, texto ou voz, localização, restrições de acessibilidade e previsão do tempo para gerar um itinerário coerente. O usuário pode trocar uma parada sem refazer o restante do passeio.

## Funcionalidades do MVP

- Entrada por voz, texto ou seleção rápida.
- Roteiro de até cinco paradas.
- Integração de espaços culturais, eventos, cafeterias, parques e restaurantes.
- Filtros rígidos para acessibilidade, data, ambiente e rejeições locais.
- Resumo de custo e tempo estimados.
- Tags padronizadas e tags extras.
- Troca individual de parada.
- Mapa com localização do usuário e paradas.
- Abertura da parada no Google Maps ou Waze.
- Feedback “Gostei / Não gostei” armazenado localmente.

## Fontes e integrações

- API do Mapa da Cultura: espaços e eventos culturais.
- OpenStreetMap/Overpass: cafeterias, parques, restaurantes e locais de lazer.
- Open-Meteo: previsão do tempo usada pelo backend.
- API de LLM: interpretação e escolha entre candidatos já filtrados.
- Google Maps e Waze: links externos de navegação.

O aplicativo mobile não consulta o banco ou APIs externas de dados diretamente.

## Arquitetura

O sistema trabalha em dois tempos:

1. **Segundo plano:** GitHub Actions coleta, limpa, padroniza e atualiza dados no Supabase diariamente.
2. **Tempo real:** Flutter envia texto/voz, GPS e feedback local; FastAPI consulta dados ativos, aplica filtros, consulta o tempo e pede à IA que ordene até cinco candidatos válidos.

```text
Flutter -> FastAPI -> Supabase
                 -> Open-Meteo
                 -> API de LLM
```

## Tecnologias

| Camada | Tecnologias |
|---|---|
| Coleta, limpeza e EDA | Python, Pandas, Jupyter Notebook |
| Banco oficial | Supabase/PostgreSQL |
| Automação | GitHub Actions |
| Backend e IA | Python, FastAPI, Pydantic, Open-Meteo, API de LLM |
| Mobile | Flutter/Dart, speech_to_text, flutter_map, geolocator, url_launcher, shared_preferences |

## Organização do repositório

```text
backend/   API FastAPI e regras do T3
data/      exemplos compartilhados e contrato dos dados
t2/        coleta, amostras, testes e documentação do T2
docs/      arquitetura e contratos
mobile/    futuro aplicativo Flutter (T4)
prompts/   templates versionados de IA
assets/    imagens do projeto
```

## Divisão do trabalho

- **T1 — Dados:** limpeza, padronização, EDA antes/depois e apoio aos testes dos roteiros.
- **T2 — Coleta e banco:** API do Mapa da Cultura, Overpass, Supabase, upsert/inativação e GitHub Actions ([pasta e documentação](t2/README.md)).
- **T3 — Backend e IA:** FastAPI, Supabase, Open-Meteo, filtros rígidos, prompts, cálculo e troca de parada.
- **T4 — Mobile:** voz/texto, mapa, GPS, exportação para mapas, troca e feedback local.

## Executar o backend atual

```bash
cd backend
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload
```

Documentação: `http://127.0.0.1:8000/docs`

## Testes

```bash
cd backend
.venv/bin/pytest -q
```

## Documentação técnica

- [Arquitetura do T3](docs/arquitetura-t3.md)
- [Contrato da API](docs/contrato-api-t3.md)
- [Contrato dos dados](docs/contrato-dados.md)
- [Plano de testes](docs/plano-testes-t3.md)
