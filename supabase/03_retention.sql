-- ============================================================================
-- Delivery MVP — Retencao de Dados (economia do plano gratuito de 500 MB)
-- Mantem os resumos em public.pedidos e limpa detalhes (pedido_itens) > 90 dias
-- ============================================================================

create or replace function public.limpar_pedido_itens_antigos(p_dias integer default 90)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_removidos integer;
begin
  if p_dias < 30 then
    raise exception 'Por seguranca, a retencao minima permitida e 30 dias.';
  end if;

  delete from public.pedido_itens pi
  using public.pedidos p
  where pi.pedido_id = p.id
    and p.data_referencia < ((now() at time zone 'America/Sao_Paulo')::date - p_dias);

  get diagnostics v_removidos = row_count;
  return v_removidos;
end;
$$;

-- Somente SQL Editor / service_role pode executar a limpeza
revoke all on function public.limpar_pedido_itens_antigos(integer) from public, anon, authenticated;

-- Exemplo para rodar manualmente quando quiser:
-- select public.limpar_pedido_itens_antigos(90);

-- Opcional (se habilitar a extensao pg_cron no painel do Supabase):
-- select cron.schedule(
--   'limpeza-itens-90-dias',
--   '0 4 * * 0', -- domingos as 04:00 UTC
--   $$select public.limpar_pedido_itens_antigos(90);$$
-- );

