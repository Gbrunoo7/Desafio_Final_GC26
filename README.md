<h1 align="center"> <span style="color:blue">DESAFIO FINAL GC 26</span> — Itinerários Personalizados</h1>

<p align="center">
  <a href="https://github.com/Gbrunoo7/Desafio_Final_GC26/actions/workflows/ci.yml">
    <img src="https://github.com/Gbrunoo7/Desafio_Final_GC26/actions/workflows/ci.yml/badge.svg?branch=main" alt="Testes">
  </a>
  <a href="https://github.com/Gbrunoo7/Desafio_Final_GC26/actions/workflows/deploy-mobile.yml">
    <img src="https://github.com/Gbrunoo7/Desafio_Final_GC26/actions/workflows/deploy-mobile.yml/badge.svg?branch=main" alt="Deploy Mobile">
  </a>
  <a href="https://github.com/Gbrunoo7/Desafio_Final_GC26/actions/workflows/pipeline-dados.yml">
    <img src="https://github.com/Gbrunoo7/Desafio_Final_GC26/actions/workflows/pipeline-dados.yml/badge.svg?branch=main" alt="Pipeline de dados">
  </a>
  <a href="https://itinerarios-api-e7l1.onrender.com/docs">
    <img src="https://img.shields.io/badge/API-Render-46E3B7?style=flat&logo=render&logoColor=white" alt="API no Render">
  </a>
  <a href="https://gbrunoo7.github.io/Desafio_Final_GC26/">
    <img src="https://img.shields.io/badge/App_Web-Abrir_Demo-E84060?style=flat&logo=flutter&logoColor=white" alt="Abrir App Web">
  </a>
  <a href="https://github.com/Gbrunoo7/Desafio_Final_GC26/releases/tag/latest-apk">
    <img src="https://img.shields.io/badge/Android-Baixar_APK-50C4C2?style=flat&logo=android&logoColor=202020" alt="Baixar APK">
  </a>
</p>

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

# Itinerários Personalizados — MVP

> Em desenvolvimento. Escopo completo em [docs/mvp.md](docs/mvp.md).

Solução hiperpersonalizada de lazer e turismo: o usuário diz o que quer fazer e recebe um roteiro acessível de até cinco paradas, combinando espaços e eventos culturais com cafeterias, parques e restaurantes, sem precisar planejar.

**Pergunta essencial:** como facilitar a descoberta e a combinação de eventos e locais de lazer de forma personalizada e acessível, sem sobrecarregar o usuário na etapa de planejamento?

## Funcionalidades

- Entrada por voz (transcrita no celular), texto ou seleção rápida.
- Roteiro de até 5 paradas escolhido pela IA, considerando perfil, acessibilidade e previsão do tempo.
- Resumo de custo e tempo totais.
- Tags padronizadas.
- Troca de uma única parada mantendo o restante.
- Mapa com a posição do usuário, as paradas e a distância.
- Abertura de cada parada no Google Maps ou no Waze.
- Feedback "Gostei / Não gostei" salvo no aparelho.

## Arquitetura

```text
Segundo plano (GitHub Actions, diário)
  Mapa da Cultura + Overpass -> limpeza (T1) -> upsert/inativação -> Supabase

Tempo real
  Flutter --texto, GPS, feedback--> FastAPI -> Supabase   (locais ativos)
                                           -> Open-Meteo (previsão)
                                           -> API de LLM (escolhe entre candidatos filtrados)
```

O aplicativo nunca acessa o banco nem as APIs de dados diretamente. A IA só escolhe entre candidatos que passaram pelos filtros rígidos, e a resposta dela é validada.

## Organização do repositório

```text
.github/workflows/  CI dos testes e pipeline diário de dados (T2)
backend/            API FastAPI, filtros rígidos e IA (T3)
data/               exemplos pequenos no formato do contrato
docs/               MVP, arquitetura, contratos e plano de testes
mobile/             aplicativo Flutter (T4): lib/ (models, services, screens, widgets, theme), android/, ios/ e test/
prompts/            templates versionados da IA (T3)
t1/                 limpeza, padronização e EDA
t2/                 coleta, schema do Supabase e upsert
assets/             imagens do README
```

## Divisão do trabalho

| Frente | Escopo |
|---|---|
| [T1 — Limpeza e EDA](t1/README.md) | EDA antes/depois, módulo de limpeza e padronização, apoio aos testes da IA. |
| [T2 — Coleta, banco e automação](t2/README.md) | Mapa da Cultura, Overpass, Supabase com travas de contrato, upsert/inativação, GitHub Actions. |
| [T3 — Backend e IA](docs/arquitetura-t3.md) | FastAPI, Supabase, Open-Meteo, filtros rígidos, prompts, custo/tempo e troca de parada. |
| [T4 — Mobile](mobile/README.md) | Voz/texto, itinerário, mapa e GPS, Maps/Waze, troca de parada, feedback local. |

## Tecnologias

| Camada | Tecnologias |
|---|---|
| Coleta, limpeza e EDA | Python, Pandas, Jupyter Notebook |
| Banco oficial | Supabase (PostgreSQL) |
| Automação | GitHub Actions |
| Backend e IA | Python, FastAPI, Pydantic, Open-Meteo, API de LLM |
| Mobile | Flutter/Dart, speech_to_text, flutter_map, geolocator, url_launcher, shared_preferences |

## Executar o backend

```bash
cd backend
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --reload
```

Documentação interativa: `http://127.0.0.1:8000/docs`

Sem `SUPABASE_URL`, o backend usa os dados reais limpos pelo T1 ([`t1/processed/lugares_padronizados.json`](t1/processed/lugares_padronizados.json)). Para usar o arquivo pequeno de exemplo, defina `LOCAL_DATA_PATH=data/lugares_exemplo.json` (caminho relativo à raiz do repositório). A IA é o Google Gemini: com `AI_API_KEY` vazia (chave gratuita em [aistudio.google.com/apikey](https://aistudio.google.com/apikey)), o roteiro é montado por regras.

### Publicar no Render

O arquivo [`render.yaml`](render.yaml) descreve o serviço (plano gratuito). No Render: **New → Blueprint**, escolha este repositório e preencha em *Environment* os segredos `SUPABASE_URL`, `SUPABASE_ANON_KEY` e `AI_API_KEY`. Sem os segredos do Supabase, o serviço lê os dados reais em `t1/processed/lugares_padronizados.json`. O deploy é refeito a cada push na `main` que altere `backend/`, `prompts/`, `data/` ou esse arquivo. O plano gratuito hiberna após 15 min sem uso; a primeira requisição depois disso pode levar cerca de 50 s.

API publicada: **https://itinerarios-api-e7l1.onrender.com** (documentação interativa em [`/docs`](https://itinerarios-api-e7l1.onrender.com/docs)).

Guias: [colocar o Supabase oficial no ar](docs/guia-supabase.md) e [roteiro da demonstração](docs/roteiro-demo.md).

No app, use essa URL: `flutter run --dart-define=API_BASE_URL=https://itinerarios-api-e7l1.onrender.com`. O app web (GitHub Pages) e o APK já são compilados com ela pela variável `API_BASE_URL` do repositório (Settings → Secrets and variables → Actions → Variables); sem a variável, saem em modo simulado.

## Executar o aplicativo mobile (Flutter / Android via USB)

Com o backend rodando na porta `8000` e o celular Android conectado com **Depuração USB** ativada:

```bash
adb reverse tcp:8000 tcp:8000
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Sem backend ligado, é possível testar com dados locais passando `--dart-define=USE_MOCK_API=true` ou alternando pelo botão **API / Mock** no topo da Home. Mais detalhes técnicos em [mobile/README.md](mobile/README.md).

## Testes

```bash
cd backend && .venv/bin/pytest -q      # backend
python -m pytest t2/tests -q           # coleta (na raiz)
cd mobile && flutter test              # mobile
```

## Documentação

- [MVP completo](docs/mvp.md)
- [Contrato dos dados](docs/contrato-dados.md)
- [Arquitetura do T3](docs/arquitetura-t3.md)
- [Contrato da API](docs/contrato-api-t3.md)
- [Plano de testes](docs/plano-testes-t3.md)
