-- Tabela oficial de locais e eventos (contrato em docs/contrato-dados.md).
-- As restrições CHECK são as "travas de contrato": o banco recusa registros fora do padrão.

create table if not exists public.lugares (
    fonte                 text        not null check (length(trim(fonte)) > 0),
    id_origem             text        not null check (length(trim(id_origem)) > 0),
    tipo                  text        not null check (tipo in ('local_fixo', 'evento')),
    nome                  text        not null check (length(trim(nome)) > 0),
    categoria             text        not null check (length(trim(categoria)) > 0),
    endereco              text        not null,
    latitude              double precision not null check (latitude between -90 and 90),
    longitude             double precision not null check (longitude between -180 and 180),
    ativo                 boolean     not null default true,
    atualizado_em         timestamptz not null default now(),
    ambiente              text        not null check (ambiente in ('aberto', 'fechado', 'misto')),
    custo_tipo            text        not null check (custo_tipo in ('gratis', 'pago', 'nao_informado')),
    duracao_media_min     integer     not null check (duracao_media_min >= 0),
    agenda_evento         jsonb,
    horario_funcionamento jsonb       not null,
    acessibilidade        jsonb       not null,
    valor_estimado        double precision check (valor_estimado is null or valor_estimado >= 0),
    descricao             text,
    link_origem           text,
    tags_extras           text[]      not null default '{}',

    -- Upsert pela combinação estável de fonte e id_origem.
    primary key (fonte, id_origem),

    -- Evento exige agenda preenchida.
    -- "is true" evita que um valor NULL (campo ausente) passe pela trava.
    constraint evento_tem_agenda check ((
        tipo <> 'evento'
        or (jsonb_typeof(agenda_evento) = 'object' and agenda_evento <> '{}'::jsonb)
    ) is true),
    constraint horario_valido check ((
        horario_funcionamento ->> 'status' in ('estruturado', 'texto_livre', 'nao_informado')
        and coalesce(jsonb_typeof(horario_funcionamento -> 'dias'), 'null') in ('object', 'null')
    ) is true),
    constraint acessibilidade_valida check ((
        acessibilidade ->> 'selo' in ('confirmada', 'parcial', 'nao_informada')
        and acessibilidade ->> 'tem_rampa' in ('sim', 'nao', 'nao_informado')
        and jsonb_typeof(acessibilidade -> 'outros_itens') = 'array'
    ) is true)
);

create index if not exists lugares_ativos_idx on public.lugares (ativo, tipo);

-- O backend lê com a chave anon apenas registros ativos.
-- A escrita (pipeline) usa a service role, que ignora RLS.
alter table public.lugares enable row level security;

drop policy if exists "leitura de ativos" on public.lugares;
create policy "leitura de ativos" on public.lugares
    for select to anon using (ativo);
