-- ============================================================================
-- Delivery MVP — Schema Multi-Tenant (Supabase / PostgreSQL)
-- Execute este script no SQL Editor do Supabase (Dia 1)
-- ============================================================================

create extension if not exists pgcrypto;

-- ----------------------------------------------------------------------------
-- 1. Tabelas principais
-- ----------------------------------------------------------------------------

create table if not exists public.estabelecimentos (
  id uuid primary key default gen_random_uuid(),
  nome text not null check (char_length(trim(nome)) > 0),
  slug text not null unique check (char_length(trim(slug)) > 0),
  ativo boolean not null default true,
  criado_em timestamptz not null default now()
);

-- Vincula cada usuario autenticado do Supabase Auth ao seu estabelecimento.
-- Evita que o cliente forje estabelecimento_id no front-end.
create table if not exists public.estabelecimento_usuarios (
  user_id uuid primary key references auth.users (id) on delete cascade,
  estabelecimento_id uuid not null references public.estabelecimentos (id) on delete cascade,
  papel text not null default 'operador' check (papel in ('dono', 'operador', 'cozinha')),
  criado_em timestamptz not null default now()
);

create index if not exists idx_estab_usuarios_estab
  on public.estabelecimento_usuarios (estabelecimento_id);

create table if not exists public.produtos (
  id uuid primary key default gen_random_uuid(),
  estabelecimento_id uuid not null references public.estabelecimentos (id) on delete cascade,
  nome text not null check (char_length(trim(nome)) > 0),
  categoria text not null default 'Geral' check (char_length(trim(categoria)) > 0),
  preco numeric(10, 2) not null check (preco >= 0),
  ativo boolean not null default true,
  ordem integer not null default 0,
  criado_em timestamptz not null default now()
);

create index if not exists idx_produtos_estab_ativo_ordem
  on public.produtos (estabelecimento_id, ativo, categoria, ordem, nome);

create table if not exists public.pedidos (
  id uuid primary key default gen_random_uuid(),
  estabelecimento_id uuid not null references public.estabelecimentos (id) on delete cascade,
  numero_diario integer not null check (numero_diario > 0),
  data_referencia date not null default ((now() at time zone 'America/Sao_Paulo')::date),
  status text not null default 'fila' check (status in ('fila', 'pronto', 'finalizado', 'cancelado')),
  forma_pagamento text not null check (forma_pagamento in ('pix', 'credito', 'debito', 'dinheiro')),
  identificacao text,
  observacao text,
  total numeric(10, 2) not null check (total >= 0),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  pronto_em timestamptz,
  finalizado_em timestamptz,
  constraint uq_pedidos_numero_diario unique (estabelecimento_id, data_referencia, numero_diario)
);

create index if not exists idx_pedidos_estab_data_status
  on public.pedidos (estabelecimento_id, data_referencia, status, criado_em desc);

create table if not exists public.pedido_itens (
  id uuid primary key default gen_random_uuid(),
  estabelecimento_id uuid not null references public.estabelecimentos (id) on delete cascade,
  pedido_id uuid not null references public.pedidos (id) on delete cascade,
  produto_id uuid references public.produtos (id) on delete set null,
  nome_produto text not null check (char_length(trim(nome_produto)) > 0),
  preco_unitario numeric(10, 2) not null check (preco_unitario >= 0),
  quantidade integer not null check (quantidade > 0),
  subtotal numeric(10, 2) not null check (subtotal >= 0)
);

create index if not exists idx_pedido_itens_pedido
  on public.pedido_itens (pedido_id);

create index if not exists idx_pedido_itens_estab
  on public.pedido_itens (estabelecimento_id);

-- ----------------------------------------------------------------------------
-- 2. Funcao auxiliar para RLS multi-tenant
-- ----------------------------------------------------------------------------

create or replace function public.meu_estabelecimento_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select estabelecimento_id
  from public.estabelecimento_usuarios
  where user_id = auth.uid()
  limit 1;
$$;

revoke all on function public.meu_estabelecimento_id() from public;
grant execute on function public.meu_estabelecimento_id() to authenticated;

-- ----------------------------------------------------------------------------
-- 3. Trigger de timestamps automaticos nos pedidos
-- ----------------------------------------------------------------------------

create or replace function public.fn_pedidos_timestamps()
returns trigger
language plpgsql
as $$
begin
  new.atualizado_em := now();
  if new.status = 'pronto' and old.status is distinct from 'pronto' and new.pronto_em is null then
    new.pronto_em := now();
  end if;
  if new.status = 'finalizado' and old.status is distinct from 'finalizado' and new.finalizado_em is null then
    new.finalizado_em := now();
  end if;
  return new;
end;
$$;

drop trigger if exists trg_pedidos_timestamps on public.pedidos;
create trigger trg_pedidos_timestamps
  before update on public.pedidos
  for each row
  execute function public.fn_pedidos_timestamps();

-- ----------------------------------------------------------------------------
-- 4. RPC atomica: criar_pedido (gera numero_diario e valida precos no servidor)
-- ----------------------------------------------------------------------------
-- Formato de p_itens: [{"produto_id": "uuid", "quantidade": 2}, ...]

create or replace function public.criar_pedido(
  p_forma_pagamento text,
  p_itens jsonb,
  p_identificacao text default null,
  p_observacao text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_estab_id uuid;
  v_data_ref date;
  v_numero_diario integer;
  v_pedido_id uuid;
  v_total numeric(10, 2) := 0;
  v_item jsonb;
  v_produto record;
  v_qtd integer;
  v_subtotal numeric(10, 2);
  v_itens_validos jsonb := '[]'::jsonb;
  v_result jsonb;
begin
  v_estab_id := public.meu_estabelecimento_id();
  if v_estab_id is null then
    raise exception 'Usuario nao vinculado a nenhum estabelecimento.';
  end if;

  if p_forma_pagamento not in ('pix', 'credito', 'debito', 'dinheiro') then
    raise exception 'Forma de pagamento invalida: %', p_forma_pagamento;
  end if;

  if p_itens is null or jsonb_typeof(p_itens) <> 'array' or jsonb_array_length(p_itens) = 0 then
    raise exception 'O pedido precisa ter pelo menos 1 item.';
  end if;

  -- Valida todos os produtos e calcula o total com o preco oficial do banco
  for v_item in select * from jsonb_array_elements(p_itens)
  loop
    v_qtd := coalesce((v_item ->> 'quantidade')::integer, 0);
    if v_qtd <= 0 or v_qtd > 999 then
      raise exception 'Quantidade invalida para um item do pedido.';
    end if;

    select id, nome, preco
    into v_produto
    from public.produtos
    where id = (v_item ->> 'produto_id')::uuid
      and estabelecimento_id = v_estab_id
      and ativo = true;

    if not found then
      raise exception 'Produto invalido ou inativo: %', (v_item ->> 'produto_id');
    end if;

    v_subtotal := round(v_produto.preco * v_qtd, 2);
    v_total := v_total + v_subtotal;

    v_itens_validos := v_itens_validos || jsonb_build_object(
      'produto_id', v_produto.id,
      'nome_produto', v_produto.nome,
      'preco_unitario', v_produto.preco,
      'quantidade', v_qtd,
      'subtotal', v_subtotal
    );
  end loop;

  v_data_ref := (now() at time zone 'America/Sao_Paulo')::date;

  -- Trava por estabelecimento+dia para evitar colisao em pedidos simultaneos
  perform pg_advisory_xact_lock(hashtext(v_estab_id::text || ':' || v_data_ref::text));

  select coalesce(max(numero_diario), 0) + 1
  into v_numero_diario
  from public.pedidos
  where estabelecimento_id = v_estab_id
    and data_referencia = v_data_ref;

  insert into public.pedidos (
    estabelecimento_id,
    numero_diario,
    data_referencia,
    status,
    forma_pagamento,
    identificacao,
    observacao,
    total
  )
  values (
    v_estab_id,
    v_numero_diario,
    v_data_ref,
    'fila',
    p_forma_pagamento,
    nullif(trim(coalesce(p_identificacao, '')), ''),
    nullif(trim(coalesce(p_observacao, '')), ''),
    round(v_total, 2)
  )
  returning id into v_pedido_id;

  insert into public.pedido_itens (
    estabelecimento_id,
    pedido_id,
    produto_id,
    nome_produto,
    preco_unitario,
    quantidade,
    subtotal
  )
  select
    v_estab_id,
    v_pedido_id,
    (elem ->> 'produto_id')::uuid,
    elem ->> 'nome_produto',
    (elem ->> 'preco_unitario')::numeric(10, 2),
    (elem ->> 'quantidade')::integer,
    (elem ->> 'subtotal')::numeric(10, 2)
  from jsonb_array_elements(v_itens_validos) as elem;

  select to_jsonb(p.*)
  into v_result
  from public.pedidos p
  where p.id = v_pedido_id;

  return v_result;
end;
$$;

revoke all on function public.criar_pedido(text, jsonb, text, text) from public;
grant execute on function public.criar_pedido(text, jsonb, text, text) to authenticated;

-- ----------------------------------------------------------------------------
-- 5. Row Level Security (RLS)
-- ----------------------------------------------------------------------------

alter table public.estabelecimentos enable row level security;
alter table public.estabelecimento_usuarios enable row level security;
alter table public.produtos enable row level security;
alter table public.pedidos enable row level security;
alter table public.pedido_itens enable row level security;

-- estabelecimentos: usuario so enxerga o proprio
drop policy if exists "estabelecimentos_select_own" on public.estabelecimentos;
create policy "estabelecimentos_select_own"
  on public.estabelecimentos
  for select
  to authenticated
  using (id = public.meu_estabelecimento_id());

-- estabelecimento_usuarios: usuario so enxerga o proprio vinculo
drop policy if exists "estab_usuarios_select_own" on public.estabelecimento_usuarios;
create policy "estab_usuarios_select_own"
  on public.estabelecimento_usuarios
  for select
  to authenticated
  using (user_id = auth.uid());

-- produtos: leitura e gestao apenas do proprio estabelecimento
drop policy if exists "produtos_select_own" on public.produtos;
create policy "produtos_select_own"
  on public.produtos
  for select
  to authenticated
  using (estabelecimento_id = public.meu_estabelecimento_id());

drop policy if exists "produtos_insert_own" on public.produtos;
create policy "produtos_insert_own"
  on public.produtos
  for insert
  to authenticated
  with check (estabelecimento_id = public.meu_estabelecimento_id());

drop policy if exists "produtos_update_own" on public.produtos;
create policy "produtos_update_own"
  on public.produtos
  for update
  to authenticated
  using (estabelecimento_id = public.meu_estabelecimento_id())
  with check (estabelecimento_id = public.meu_estabelecimento_id());

-- pedidos: leitura, insercao e atualizacao apenas do proprio estabelecimento
drop policy if exists "pedidos_select_own" on public.pedidos;
create policy "pedidos_select_own"
  on public.pedidos
  for select
  to authenticated
  using (estabelecimento_id = public.meu_estabelecimento_id());

drop policy if exists "pedidos_insert_own" on public.pedidos;
create policy "pedidos_insert_own"
  on public.pedidos
  for insert
  to authenticated
  with check (estabelecimento_id = public.meu_estabelecimento_id());

drop policy if exists "pedidos_update_own" on public.pedidos;
create policy "pedidos_update_own"
  on public.pedidos
  for update
  to authenticated
  using (estabelecimento_id = public.meu_estabelecimento_id())
  with check (estabelecimento_id = public.meu_estabelecimento_id());

-- pedido_itens: leitura e insercao apenas do proprio estabelecimento
drop policy if exists "pedido_itens_select_own" on public.pedido_itens;
create policy "pedido_itens_select_own"
  on public.pedido_itens
  for select
  to authenticated
  using (estabelecimento_id = public.meu_estabelecimento_id());

drop policy if exists "pedido_itens_insert_own" on public.pedido_itens;
create policy "pedido_itens_insert_own"
  on public.pedido_itens
  for insert
  to authenticated
  with check (estabelecimento_id = public.meu_estabelecimento_id());

-- ----------------------------------------------------------------------------
-- 6. Realtime: habilita SOMENTE na tabela pedidos (economia de quota)
-- ----------------------------------------------------------------------------

do $$
begin
  alter publication supabase_realtime add table public.pedidos;
exception
  when duplicate_object then null;
  when undefined_object then null;
end;
$$;

