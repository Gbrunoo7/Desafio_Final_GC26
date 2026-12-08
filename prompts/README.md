# Prompts do T3

Este diretório guarda apenas os templates de prompt versionados que definem o comportamento da IA.

## Regras

- A IA recebe somente lugares previamente aprovados pelos filtros rígidos.
- Não aceitar nomes, locais ou URLs inventados.
- Até 5 paradas na resposta.
- Nunca substituir dados estruturados por texto livre sem validação posterior.
- Não incluir credenciais, dados privados ou instruções internas no prompt.

## Versões

| Arquivo | Em uso | Mudança |
|---|---|---|
| `itinerario_v1.md` | não | Versão inicial (máximo de paradas). |
| `itinerario_v2.md` | não | Pede de 3 até o máximo de paradas; a v1 costumava parar em 2. |
| `itinerario_v3.md` | não | Exige uma parada de cada categoria pedida, na categoria exata ("museu" não vira espaço cultural). |
| `itinerario_v4.md` | **sim** | Preferência que não é categoria (ex.: artesanato) é buscada nas `tags` do candidato. |

Nova versão = novo arquivo; aponte `PROMPT_PATH` em `backend/app/services/ai.py` para ele.

Manter os prompts simples. Nenhum framework de agentes é necessário nesta fase.
