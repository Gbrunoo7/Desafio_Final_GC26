# Contrato dos dados prioritários

Este documento define o esquema mínimo compartilhado entre T1, T2 e T3. Novas colunas exigem alinhamento prévio da equipe.

## Campos obrigatórios

| Campo | Tipo | Nulo |
|---|---|---|
| `id_origem` | texto | Não |
| `fonte` | texto | Não |
| `tipo` | `local_fixo` ou `evento` | Não |
| `nome` | texto | Não |
| `categoria` | texto | Não |
| `endereco` | texto | Não |
| `latitude` | float | Não |
| `longitude` | float | Não |
| `ativo` | boolean | Não |
| `atualizado_em` | ISO 8601 | Não |
| `ambiente` | `aberto`, `fechado` ou `misto` | Não |
| `custo_tipo` | `gratis`, `pago` ou `nao_informado` | Não |
| `duracao_media_min` | inteiro | Não |
| `agenda_evento` | objeto JSON | Sim em local fixo; não em evento |
| `horario_funcionamento.status` | `estruturado`, `texto_livre` ou `nao_informado` | Não |
| `horario_funcionamento.dias` | objeto JSON | Sim |
| `horario_funcionamento.texto_original` | texto | Sim |
| `acessibilidade.selo` | `confirmada`, `parcial` ou `nao_informada` | Não |
| `acessibilidade.tem_rampa` | `sim`, `nao` ou `nao_informado` | Não |
| `acessibilidade.outros_itens` | lista de texto | Não |
| `valor_estimado` | float | Sim |
| `descricao` | texto | Sim |
| `link_origem` | URL | Sim |
| `tags_extras` | lista de texto | Não |

## Regras do T1

- Remover duplicados.
- Remover registros sem nome ou coordenadas válidas.
- Limpar HTML em textos.
- Padronizar enums e textos úteis.
- Preencher ausências sem inventar fatos.
- Informações extras devem ir para `tags_extras`.

## Regras do T2

- Fazer upsert pela combinação estável de fonte e `id_origem`.
- Marcar eventos vencidos como inativos.
- Não renomear ou criar campos fora do contrato sem alinhamento.
- Registrar `atualizado_em` em cada sincronização.

## Regras do T3

- Validar os dados recebidos antes de aplicar filtros.
- Exigir coordenadas válidas.
- Não enviar à IA candidatos rejeitados por filtros rígidos.
- Validar que qualquer parada retornada pela IA exista entre os candidatos elegíveis.
