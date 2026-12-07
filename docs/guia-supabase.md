# Guia: colocar o Supabase oficial no ar (T2)

Hoje o backend publicado lê os dados limpos do T1 direto do repositório
(`t1/processed/lugares_padronizados.json`). Com o Supabase, o pipeline diário atualiza a base
sozinho e o backend passa a ler dela. São cerca de 15 minutos.

Quem fizer precisa de acesso de administrador ao repositório no GitHub (para cadastrar secrets)
e ao serviço no Render (para cadastrar a URL e a chave de leitura).

## 1. Criar o projeto

1. Entre em [supabase.com](https://supabase.com) → **Start your project** (dá para entrar com o GitHub).
2. **New project**:
   - **Name:** `itinerarios-personalizados`
   - **Database password:** gere uma e guarde num gerenciador de senhas (não vamos usá-la no código).
   - **Region:** `South America (São Paulo)`.
   - Plano **Free**.
3. Espere o projeto terminar de subir (1 a 2 minutos).

## 2. Criar a tabela

1. Menu da esquerda → **SQL Editor** → **New query**.
2. Copie todo o conteúdo de [`t2/supabase/schema.sql`](../t2/supabase/schema.sql), cole e clique em **Run**.
3. Confira em **Table Editor**: a tabela `lugares` aparece, vazia.

O script cria as travas do contrato (o banco recusa registro fora do padrão) e a regra de
segurança que deixa a chave pública ler **só lugares ativos**.

## 3. Pegar a URL e as duas chaves

Menu da esquerda → **Project Settings** (engrenagem) → **API Keys** (e **Data API** para a URL).

| O quê | Onde aparece | Para que serve |
|---|---|---|
| **Project URL** | Data API (ou topo da página de API), `https://xxxx.supabase.co` | Backend e pipeline |
| **Chave pública** | `publishable` (`sb_publishable_...`) ou, na aba *Legacy API Keys*, `anon` (`eyJ...`) | Backend (só lê lugares ativos) |
| **Chave secreta** | `secret` (`sb_secret_...`) ou, na aba *Legacy API Keys*, `service_role` (`eyJ...`) | Pipeline (grava) |

Os dois formatos funcionam no backend e no pipeline. **A chave secreta ignora todas as regras de
segurança:** ela vai só nos secrets do GitHub. Nunca no app, no Render, no `.env` versionado ou
em mensagem de grupo.

## 4. Cadastrar os secrets do pipeline (GitHub)

No repositório → **Settings** → **Secrets and variables** → **Actions** → aba **Secrets** →
**New repository secret**, duas vezes:

| Nome | Valor |
|---|---|
| `SUPABASE_URL` | a Project URL |
| `SUPABASE_SERVICE_ROLE_KEY` | a chave **secreta** |

## 5. Encher a tabela pela primeira vez

1. GitHub → **Actions** → **Pipeline de dados** → **Run workflow** → branch `main` → **Run workflow**.
2. Leva de 2 a 5 minutos. O passo "Upsert e inativação de eventos vencidos no Supabase" deve
   mostrar algo como `Enviados 1642 lugares (...)`. Se aparecer o aviso "upsert pulado", os
   secrets do passo 4 não foram encontrados (confira os nomes).
3. No Supabase → **Table Editor** → `lugares`: os registros aparecem.

Daí em diante o pipeline roda sozinho todo dia às 3h (horário de Brasília).

Se o passo de coleta do OpenStreetMap avisar que caiu no Nominatim, o Overpass público estava
fora do ar: a base fica menor naquele dia (cerca de 100 lugares do OSM em vez de ~1.600) e
volta ao normal na execução seguinte.

## 6. Ligar o backend ao Supabase (Render)

Só depois do passo 5, porque com a tabela vazia a API não teria lugares para sugerir.

No Render → serviço **itinerarios-api** → **Environment** → preencha:

| Variável | Valor |
|---|---|
| `SUPABASE_URL` | a Project URL |
| `SUPABASE_ANON_KEY` | a chave **pública** |

**Save Changes**. O Render publica de novo sozinho em 2 a 3 minutos.

## 7. Conferir

```bash
curl -s -X POST https://itinerarios-api-e7l1.onrender.com/itineraries \
  -H 'content-type: application/json' \
  -d '{"text":"museu e café","location":{"latitude":-30.0277,"longitude":-51.2287},"date":"2026-12-12"}'
```

Deve voltar um roteiro com lugares reais. Se voltar `502`, a URL ou a chave pública estão
erradas: corrija no Render, ou apague as duas variáveis para voltar a ler o arquivo do repositório.

## Para desfazer

Apagar `SUPABASE_URL` e `SUPABASE_ANON_KEY` no Render faz o backend voltar a ler o arquivo do
T1 no repositório. O pipeline continua gravando no Supabase sem afetar a API.
