-- ============================================================================
-- Delivery MVP — Seed Demo ("Lancheria Demo" + 12 produtos)
-- Execute APOS o 01_schema.sql no SQL Editor do Supabase
-- ============================================================================

-- 1. Cria o estabelecimento ficticio (idempotente)
insert into public.estabelecimentos (nome, slug, ativo)
values ('Lancheria Demo', 'lancheria-demo', true)
on conflict (slug) do update set nome = excluded.nome
returning id, nome, slug;

-- 2. Popula 12 produtos (apenas se ainda nao existirem para este estabelecimento)
do $$
declare
  v_estab_id uuid;
begin
  select id into v_estab_id
  from public.estabelecimentos
  where slug = 'lancheria-demo';

  if not exists (
    select 1 from public.produtos where estabelecimento_id = v_estab_id
  ) then
    insert into public.produtos (estabelecimento_id, nome, categoria, preco, ordem) values
      (v_estab_id, 'X-Burguer Clássico',   'Lanches',   22.00, 1),
      (v_estab_id, 'X-Salada Especial',    'Lanches',   25.00, 2),
      (v_estab_id, 'X-Bacon Duplo',        'Lanches',   31.00, 3),
      (v_estab_id, 'X-Frango Crocante',    'Lanches',   27.00, 4),
      (v_estab_id, 'X-Tudo da Casa',       'Lanches',   36.00, 5),
      (v_estab_id, 'Batata Frita Pequena', 'Porções',   14.00, 1),
      (v_estab_id, 'Batata Frita Grande',  'Porções',   24.00, 2),
      (v_estab_id, 'Onion Rings',          'Porções',   19.00, 3),
      (v_estab_id, 'Coca-Cola Lata 350ml', 'Bebidas',    7.00, 1),
      (v_estab_id, 'Guaraná Lata 350ml',   'Bebidas',    6.50, 2),
      (v_estab_id, 'Suco Natural Laranja', 'Bebidas',   10.00, 3),
      (v_estab_id, 'Brownie com Sorvete',  'Sobremesas',18.00, 1);
  end if;
end;
$$;

-- 3. Vincular seu usuario de teste criado em Authentication > Users
-- PASSO A: Crie um usuario em Supabase Dashboard > Authentication > Users
--          (ex.: demo@lancheriademo.com.br / senha forte, marcando Auto Confirm User)
-- PASSO B: Descomente e rode o bloco abaixo trocando o e-mail pelo usuario criado:

/*
insert into public.estabelecimento_usuarios (user_id, estabelecimento_id, papel)
select u.id, e.id, 'dono'
from auth.users u
cross join public.estabelecimentos e
where u.email = 'demo@lancheriademo.com.br'
  and e.slug = 'lancheria-demo'
on conflict (user_id) do update
  set estabelecimento_id = excluded.estabelecimento_id,
      papel = excluded.papel;
*/

