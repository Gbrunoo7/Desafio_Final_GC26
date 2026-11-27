# Arquitetura do T3 — Backend e IA

## Objetivo

O T3 expõe uma API FastAPI que gera itinerários hiperpersonalizados a partir de dados já coletados e normalizados pelo T2, perfil enviado pelo aplicativo Flutter e previsão atual da Open-Meteo.

## Responsabilidades

- Validar entrada e dados recebidos com Pydantic.
- Ler locais ativos e eventos válidos no Supabase.
- Consultar Open-Meteo no momento da solicitação.
- Aplicar filtros rígidos antes de usar IA.
- Permitir apenas candidatos elegíveis ao modelo de linguagem.
- Validar que a IA retornou IDs existentes e até cinco paradas.
- Calcular custo e tempo estimados.
- Trocar apenas uma parada solicitada pelo usuário a partir do estado enviado na requisição.
- Não persistir sessões ou roteiros para viabilizar a troca.

O backend não coleta APIs de dados, não atualiza eventos vencidos e não consulta banco diretamente no aplicativo mobile.

## Estrutura mínima

- `backend/app/main.py`: inicialização e rotas HTTP.
- `backend/app/schemas.py`: entrada HTTP e contrato compartilhado dos lugares.
- `backend/app/services/supabase.py`: leitura dos dados normalizados.
- `backend/app/services/weather.py`: consulta da Open-Meteo.
- `backend/app/services/itinerary.py`: filtros rígidos e cálculos.
- `backend/app/services/ai.py`: prompt, chamada e validação da IA.
- `backend/tests`: testes de contrato e regras críticas.

## Dois fluxos

### Segundo plano

O GitHub Actions executa o pipeline criado pelos T1/T2: coleta Mapa da Cultura e Overpass, limpa dados, padroniza os enums, faz upsert no Supabase e inativa eventos vencidos.

### Tempo real

1. O Flutter captura voz, texto ou seleção rápida.
2. O aplicativo envia texto, coordenadas GPS e feedback local.
3. O backend consulta os dados ativos no Supabase.
4. O backend consulta a previsão da Open-Meteo.
5. Filtros rígidos removem candidatos incompatíveis.
6. A IA interpreta a intenção e escolhe/ordena candidatos já elegíveis.
7. O backend valida IDs, custo, tempo e limite de cinco paradas.
8. O JSON é devolvido ao Flutter.

### Troca stateless

1. O Flutter envia os filtros originais, as paradas atuais e o índice a substituir.
2. O backend aplica novamente filtros rígidos e exclui o local atual e rejeitados.
3. O backend escolhe uma substituta elegível e valida o contrato completo do lugar.
4. O backend substitui somente a posição informada e devolve a lista atualizada.
5. Nenhum roteiro anterior precisa existir no servidor ou sobreviver a reinicializações.

## Endpoints

- `GET /health`: estado da API.
- `POST /itineraries`: gera um roteiro.
- `POST /itineraries/stops/replace`: troca uma parada sem estado persistido.
- `POST /itineraries/{itinerary_id}/stops/{stop_index}/replace`: alias compatível que recebe o mesmo payload stateless.

## Integrações externas

- Supabase: fonte dos dados oficiais.
- Open-Meteo: clima em tempo real.
- API de LLM: interpretação e seleção controlada.

Não são chamados pelo Flutter.

## Segurança do uso da IA

A IA não pode criar candidatos, URLs ou coordenadas. Ela recebe apenas lugares aprovados pelos filtros. A resposta é validada e rejeitada caso contenha um lugar não elegível, mais de cinco paradas ou formato inválido.

## Decisões para evitar complexidade

- Um único serviço FastAPI.
- Nenhum microserviço ou fila nesta fase.
- Nenhum cache persistente sem necessidade comprovada.
- Nenhuma persistência de sessão ou roteiro para troca.
- Nenhuma abstração genérica de banco.
- Variáveis de ambiente como configuração única.
