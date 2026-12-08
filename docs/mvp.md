# MVP — PorAI (itinerários personalizados)

**Integrantes:** Adrielly Santos de Araújo, Gabriel Bruno Oliveira, Nickolas Matheus, Gabriela Fagundes de Mattos e Wesley Stark Ferreira.

Este é o documento de referência do escopo. Os demais documentos em `docs/` detalham partes dele.

## 1. Objetivo e escopo

- **Grande ideia:** solução hiperpersonalizada para o contexto de lazer e turismo.
- **Pergunta essencial:** como facilitar a descoberta e a combinação de eventos e locais de lazer de forma personalizada e acessível, sem sobrecarregar o usuário na etapa de planejamento?
- **Desafio:** criar uma solução baseada em IA que gere itinerários personalizados integrando perfil do usuário, acessibilidade e agenda de eventos locais, reduzindo a fadiga de planejamento.

### Alinhamento com os requisitos obrigatórios

| Requisito | Como o MVP atende |
|---|---|
| IA para resolver um problema | Interpreta a intenção do usuário, seleciona e ordena até 5 paradas coerentes e apoia a troca individual de locais. |
| Limpeza e tratamento de dados | Dados reais tratados: remoção de duplicados, descarte de registros sem coordenadas/nome, tratamento de nulos e padronização de acessibilidade, custo e ambiente. |
| Manipulação de dados (EDA) | Análise exploratória da base real antes e depois da limpeza, mapeando lacunas de acessibilidade, horários e preços. |
| Automação | Pipeline agendado no GitHub Actions busca eventos novos, limpa e atualiza o banco sem intervenção manual. |

## 2. Funcionalidades

- **Captura de perfil por voz:** entrada principal por voz (transcrita no celular), com opção de texto ou perguntas de seleção rápida.
- **Itinerário de até 5 paradas:** a IA combina espaços/eventos culturais com cafeterias, parques, restaurantes e outros locais de lazer, com base no perfil, no desejo do dia, nas restrições de acessibilidade e na previsão do tempo.
- **Resumo de custo e tempo:** gasto total e tempo total estimados.
- **Tags padronizadas:** exibição das tags já tratadas no banco.
- **Troca rápida:** substitui apenas um local, mantendo o restante do roteiro.
- **Mapa de pontos e distância:** posição do usuário e pinos das paradas, com cálculo de distância (sem navegação curva a curva).
- **Exportação para GPS externo:** cada parada abre no Google Maps ou no Waze.
- **Feedback pós-passeio:** "Gostei / Não gostei" salvo localmente no aparelho, sem login.

## 3. APIs e fontes de dados

| Fonte | Uso | Quando |
|---|---|---|
| API Mapa da Cultura | Espaços culturais fixos (museus, teatros, bibliotecas, centros culturais) e eventos temporários, com acessibilidade. | Segundo plano |
| OpenStreetMap — Overpass API | Cafeterias, parques, restaurantes e outros locais de lazer, consolidados na mesma tabela. | Segundo plano |
| Open-Meteo | Previsão do tempo para a cidade e data escolhidas; remove locais abertos com chuva. | Tempo real |
| API de LLM | Interpreta o texto, seleciona/ordena até 5 paradas entre candidatos filtrados e gera justificativa curta. | Tempo real |
| Google Maps e Waze | Abertura do app de navegação pelas coordenadas da parada. | Link externo |

## 4. Fluxo do sistema

O aplicativo mobile **não** consulta APIs de eventos nem acessa o banco diretamente.

### Fluxo 1 — Segundo plano (automático)

1. O GitHub Actions executa o pipeline periodicamente (diariamente).
2. Coleta espaços e eventos no Mapa da Cultura e locais de lazer no OpenStreetMap.
3. A limpeza remove duplicados, limpa HTML, aplica as regras padrão (ambiente, selo de acessibilidade, rampa, tipo de custo, duração média) e marca eventos encerrados como inativos.
4. Os dados tratados são gravados por upsert no Supabase (ou banco local).

### Fluxo 2 — Tempo real

1. O usuário fala ou digita no app Flutter o que deseja fazer.
2. O Flutter envia o texto, as coordenadas do GPS e o histórico local de feedbacks ao backend FastAPI.
3. O backend lê locais e eventos ativos no Supabase, consulta a Open-Meteo e aplica filtros rígidos (data válida, chuva, acessibilidade obrigatória como rampa, locais rejeitados).
4. O backend envia apenas os candidatos filtrados à IA, que escolhe e ordena até 5 paradas; o backend calcula custo e tempo e devolve o JSON para o Flutter exibir na tela e no mapa.

## 5. Tecnologias

| Camada | Tecnologias |
|---|---|
| Coleta, limpeza e EDA | Python, Pandas, Jupyter Notebook |
| Banco oficial | Supabase (PostgreSQL) |
| Automação | GitHub Actions |
| Backend e IA | Python, FastAPI, Pydantic, Open-Meteo, API de LLM |
| Mobile | Flutter (Dart), speech_to_text, flutter_map + OpenStreetMap, geolocator, url_launcher, shared_preferences |
| Repositório | GitHub (monorepo) |

## 6. Divisão de trabalho

| Frente | Responsabilidades | Pasta |
|---|---|---|
| **T1 — Limpeza, padronização e EDA** | EDA inicial do JSON bruto, módulo de limpeza e padronização (nulos, ambiente, acessibilidade, rampa, duração e tags), EDA final e apoio aos testes dos roteiros da IA. | [`t1/`](../t1/) |
| **T2 — Coleta, banco e automação** | Coleta do Mapa da Cultura e do Overpass, estrutura do banco no Supabase com travas de contrato, upsert/inativação de eventos vencidos e automação no GitHub Actions. | [`t2/`](../t2/), [`.github/workflows/`](../.github/workflows/) |
| **T3 — Backend e IA** | API FastAPI ligada ao Supabase, previsão do tempo, filtros rígidos, prompts, geração de roteiros de até 5 paradas, cálculo de custo/tempo e troca individual de parada. | [`backend/`](../backend/), [`prompts/`](../prompts/) |
| **T4 — Mobile** | Conversa por voz/texto/seleção, tela do itinerário (custo/tempo, selos, tags), mapa com GPS e distância, exportação para Waze/Google Maps, troca de parada, feedback local e integração HTTP com o backend. | [`mobile/`](../mobile/) |

## 7. Contrato de dados

Definido em [contrato-dados.md](contrato-dados.md), com exemplo em [`data/exemplo_local.json`](../data/exemplo_local.json) e a tabela correspondente em [`t2/supabase/schema.sql`](../t2/supabase/schema.sql).
