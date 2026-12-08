<h1 align="center">PorAI</h1>

<p align="center">
  <b>Seu rolê por aí, montado por IA.</b><br>
  Diga o que quer fazer. Receba um roteiro de lazer pronto, acessível e feito para o seu dia.<br>
  <sub>Desafio Final GC 26 · Equipe WANG's</sub>
</p>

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

<p align="center">
  <img src="./assets/iadados.png" height="70" alt="IA e Dados">
  &nbsp;&nbsp;
  <img src="./assets/caldeira.png" height="70" alt="Caldeira">
</p>

<p align="center">
  <a href="https://gbrunoo7.github.io/Desafio_Final_GC26/"><b>Abrir o app no navegador</b></a> ·
  <a href="https://github.com/Gbrunoo7/Desafio_Final_GC26/releases/tag/latest-apk"><b>Baixar o APK</b></a> ·
  <a href="https://itinerarios-api-e7l1.onrender.com/docs"><b>Documentação da API</b></a>
</p>

---

## O aplicativo

<table>
  <tr>
    <td align="center" width="33%">
      <img src="./assets/app/01-inicio.png" width="230" alt="Tela inicial com o botão de voz"><br>
      <b>Peça por voz ou texto</b><br>
      <sub>"Quero conhecer um museu e depois tomar um café."</sub>
    </td>
    <td align="center" width="33%">
      <img src="./assets/app/02-confirmacao.png" width="230" alt="Tela de confirmação do pedido"><br>
      <b>Confirme em uma tela</b><br>
      <sub>Orçamento, acessibilidade, transporte e data já vêm lidos do pedido.</sub>
    </td>
    <td align="center" width="33%">
      <img src="./assets/app/03-gerando.png" width="230" alt="Tela de espera com as etapas"><br>
      <b>Acompanhe a montagem</b><br>
      <sub>Previsão do tempo, escolha dos lugares e cálculo do trajeto.</sub>
    </td>
  </tr>
  <tr>
    <td align="center">
      <img src="./assets/app/04-mapa.png" width="230" alt="Roteiro no mapa"><br>
      <b>Veja o roteiro no mapa</b><br>
      <sub>Paradas, distâncias e atalho para Google Maps ou Waze.</sub>
    </td>
    <td align="center">
      <img src="./assets/app/05-lista.png" width="230" alt="Lista de paradas com a justificativa da IA"><br>
      <b>Entenda cada escolha</b><br>
      <sub>A IA explica por que cada lugar entrou. Não gostou? Troque só aquela parada.</sub>
    </td>
    <td align="center">
      <img src="./assets/app/06-detalhes.png" width="230" alt="Detalhes de uma parada"><br>
      <b>Detalhes do lugar</b><br>
      <sub>Endereço, horário, acessibilidade e tempo sugerido de visita.</sub>
    </td>
  </tr>
</table>

<sub>Capturas do app com dados reais de Porto Alegre e a API local. Na data do exemplo havia 100% de chance de chuva, por isso o aviso no topo do roteiro.</sub>

## O problema

Planejar um passeio dá trabalho: é preciso descobrir o que abre no dia, o que cabe no bolso, o que é acessível, o que combina com o clima e como juntar tudo num trajeto que faça sentido. Muita gente desiste antes de sair de casa.

> **Pergunta essencial:** como facilitar a descoberta e a combinação de eventos e locais de lazer de forma personalizada e acessível, sem sobrecarregar o usuário na etapa de planejamento?

## A solução

**PorAI** junta *por aí*, de sair pela cidade, com *IA*, que monta o roteiro. O usuário fala ou digita o que quer fazer. Em segundos recebe um roteiro de **até cinco paradas** em Porto Alegre, combinando espaços culturais com cafés, parques e restaurantes. O roteiro já considera:

- **Acessibilidade:** com "sou cadeirante" no pedido, só entram lugares com acessibilidade comprovada na fonte.
- **Orçamento:** "sem gastar nada" ou "até R$ 60" viram filtros. Preço desconhecido aparece como *a confirmar*, nunca como gratuito.
- **Clima:** com previsão de chuva, lugares ao ar livre ficam de fora, e o app avisa.
- **Agenda e horários:** só entram lugares e eventos disponíveis na data escolhida.
- **Gosto pessoal:** lugares marcados como "Não gostei" não voltam a ser sugeridos.

## Funcionalidades

| | |
|---|---|
| **Pedido em linguagem natural** | Voz (transcrita no aparelho), texto livre ou "Me surpreenda". |
| **Confirmação em uma tela** | O que veio do pedido aparece em destaque; o resto repete o último roteiro. |
| **Roteiro com IA** | O Google Gemini escolhe e ordena as paradas entre candidatos já filtrados e justifica cada escolha. |
| **Troca de uma parada** | Substitui só a parada escolhida por outra do mesmo tipo, mantendo o resto do roteiro. |
| **Mapa e navegação** | Posição do usuário, paradas, distâncias e abertura no Google Maps ou no Waze. |
| **Custo e tempo** | Estimativa total do passeio, com deslocamento conforme o meio de transporte. |
| **Progresso da visita** | Check-in automático por GPS ao chegar na parada, ou marcação manual. |
| **Feedback** | "Gostei" e "Não gostei" depois da visita, salvos no aparelho e usados nos próximos roteiros. |
| **Quando nada combina** | O app explica o motivo e oferece correções de um toque (outro orçamento, outra data). |

## Como funciona

```mermaid
flowchart LR
    subgraph diario["Pipeline diário · GitHub Actions"]
        A[Mapa da Cultura] --> C[Limpeza e padronização]
        B[OpenStreetMap / Overpass] --> C
        C --> D[(Supabase)]
    end

    subgraph tempo_real["Tempo real"]
        E[App Flutter] -->|pedido, GPS, feedback| F[API FastAPI]
        F --> G[Filtros rígidos]
        D --> G
        H[Open-Meteo] --> G
        G -->|candidatos aprovados| I[Google Gemini]
        I -->|escolha validada| F
        F -->|roteiro| E
    end
```

1. **Coleta (diária):** o GitHub Actions coleta espaços culturais do Mapa da Cultura e estabelecimentos do OpenStreetMap, padroniza tudo num [contrato de dados único](docs/contrato-dados.md) e atualiza a base.
2. **Filtros rígidos:** a API aplica acessibilidade, chuva, horário, agenda, orçamento e rejeitados *antes* da IA. A IA nunca vê um lugar que não poderia sugerir.
3. **Escolha pela IA:** o Gemini recebe uma lista curta e variada de candidatos e devolve as paradas em JSON. A resposta é validada (lugar existente, sem repetição, dentro do orçamento).
4. **Fallback seguro:** se a IA falhar ou devolver algo inválido, o roteiro é montado por regras de distância, preferência e orçamento, e o app avisa.

O aplicativo nunca acessa o banco nem as APIs de dados diretamente: tudo passa pela API.

## Dados

| | |
|---|---|
| **Lugares na base** | 1.903 em Porto Alegre (1.844 do OpenStreetMap e 59 do Mapa da Cultura) |
| **Tipos** | Restaurantes, parques e praças, bares, cafés, centros culturais, cinemas, teatros, museus e bibliotecas |
| **Atualização** | Automática, todos os dias às 3h (horário de Brasília) |
| **Qualidade** | Remoção de duplicados, de coordenadas inválidas e de pontos fora do município. Dados de contato não entram na base. |

O sistema não inventa o que a fonte não informa: acessibilidade e preço desconhecidos ficam marcados como não informados. A análise exploratória antes e depois da limpeza está em [`t1/`](t1/README.md).

## Tecnologias

| Camada | Tecnologias |
|---|---|
| Aplicativo | Flutter / Dart · speech_to_text · flutter_map · geolocator · url_launcher · shared_preferences |
| Backend | Python · FastAPI · Pydantic · httpx |
| Inteligência artificial | Google Gemini, com prompts versionados em [`prompts/`](prompts/README.md) |
| Dados | Python · Pandas · Jupyter · Supabase (PostgreSQL) |
| Fontes externas | Mapa da Cultura · OpenStreetMap (Overpass) · Open-Meteo |
| Infraestrutura | GitHub Actions (testes, pipeline de dados, build do app) · Render (API) · GitHub Pages (app web) |

## Estrutura do repositório

```text
.github/workflows/  Testes, pipeline diário de dados e deploy do app
backend/            API FastAPI: filtros rígidos, IA, clima, custo e tempo
mobile/             Aplicativo Flutter (Android e web)
prompts/            Prompts versionados da IA
t1/                 Limpeza, padronização e análise exploratória dos dados
t2/                 Coleta, schema do Supabase e carga dos dados
data/               Pequena amostra no formato do contrato
docs/               MVP, arquitetura, contratos, testes e guias
assets/             Imagens deste README
```

## Como executar

### Backend

```bash
cd backend
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env          # opcional: AI_API_KEY para usar o Gemini
uvicorn app.main:app --reload
```

A documentação interativa fica em `http://127.0.0.1:8000/docs`.

- Sem `SUPABASE_URL`, a API lê a base limpa do repositório ([`t1/processed/lugares_padronizados.json`](t1/processed/lugares_padronizados.json)).
- Sem `AI_API_KEY` (chave gratuita em [aistudio.google.com/apikey](https://aistudio.google.com/apikey)), os roteiros são montados por regras.

### Aplicativo

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=https://itinerarios-api-e7l1.onrender.com
```

- **Com a API local e um Android via USB:** `adb reverse tcp:8000 tcp:8000` e `--dart-define=API_BASE_URL=http://127.0.0.1:8000`.
- **Sem internet:** `--dart-define=USE_MOCK_API=true` usa dados simulados.

Mais detalhes em [`mobile/README.md`](mobile/README.md).

### Testes

```bash
cd backend && .venv/bin/pytest -q     # API e IA
python -m pytest t1/tests t2/tests -q  # limpeza e coleta (na raiz)
cd mobile && flutter test              # aplicativo
```

Os testes rodam no GitHub Actions a cada push e pull request.

## Deploy

| Serviço | Onde | Como |
|---|---|---|
| API | [itinerarios-api-e7l1.onrender.com](https://itinerarios-api-e7l1.onrender.com/docs) | Render, pelo [`render.yaml`](render.yaml). Republica a cada push na `main` que altere o backend, os prompts ou os dados. |
| App web | [gbrunoo7.github.io/Desafio_Final_GC26](https://gbrunoo7.github.io/Desafio_Final_GC26/) | GitHub Pages, gerado pelo workflow de deploy do app. |
| APK Android | [Releases › latest-apk](https://github.com/Gbrunoo7/Desafio_Final_GC26/releases/tag/latest-apk) | Gerado pelo mesmo workflow. |

O plano gratuito do Render hiberna após 15 minutos sem uso: a primeira requisição depois disso leva cerca de 50 segundos, e o app mostra um aviso enquanto espera.

## Documentação

| Documento | Conteúdo |
|---|---|
| [MVP](docs/mvp.md) | Escopo completo do produto |
| [Contrato dos dados](docs/contrato-dados.md) | Formato padronizado de cada lugar |
| [Arquitetura do backend](docs/arquitetura-t3.md) | Fluxo da API, filtros e IA |
| [Contrato da API](docs/contrato-api-t3.md) | Rotas, campos e erros |
| [Plano de testes](docs/plano-testes-t3.md) | Como a IA e os filtros são validados |
| [Guia do Supabase](docs/guia-supabase.md) | Como colocar o banco oficial no ar |
| [Roteiro da demonstração](docs/roteiro-demo.md) | Sequência sugerida para apresentar |

## Organização do trabalho

| Frente | Responsabilidade |
|---|---|
| [T1 · Limpeza e EDA](t1/README.md) | Análise exploratória, limpeza e padronização dos dados |
| [T2 · Coleta e automação](t2/README.md) | Coleta das fontes, Supabase e pipeline diário |
| [T3 · Backend e IA](docs/arquitetura-t3.md) | API, filtros rígidos, prompts, custo, tempo e troca de parada |
| [T4 · Mobile](mobile/README.md) | Aplicativo: voz e texto, roteiro, mapa, GPS e feedback |

## Equipe WANG's

<table>
  <tr>
    <td align="center">
      <img src="./assets/adrielly.jpg" width="110" alt="Adrielly Araújo"><br>
      <b>Adrielly Araújo</b><br>
      <sub>IA e Dados</sub>
    </td>
    <td align="center">
      <img src="./assets/gabriel.jpg" width="110" alt="Gabriel Bruno"><br>
      <b>Gabriel Bruno</b><br>
      <sub>IA e Dados</sub>
    </td>
    <td align="center">
      <img src="./assets/gabriela.jpg" width="110" alt="Gabriela Mattos"><br>
      <b>Gabriela Mattos</b><br>
      <sub>IA e Dados</sub>
    </td>
    <td align="center">
      <img src="./assets/nickolas.jpg" width="110" alt="Nickolas Matheus"><br>
      <b>Nickolas Matheus</b><br>
      <sub>IA e Dados</sub>
    </td>
    <td align="center">
      <img src="./assets/wesley.jpg" width="110" alt="Wesley Stark"><br>
      <b>Wesley Stark</b><br>
      <sub>IA e Dados</sub>
    </td>
  </tr>
</table>

---

<p align="center">
  <sub>Dados de lugares: <a href="https://mapa.cultura.gov.br">Mapa da Cultura</a> e © colaboradores do <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> (ODbL). Previsão do tempo: <a href="https://open-meteo.com">Open-Meteo</a>.</sub>
</p>
