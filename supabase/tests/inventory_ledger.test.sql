begin;
do $$
begin
  if to_regclass('public.inventory_balances') is null then
    raise exception 'Les soldes de stock ne sont pas matérialisés';
  end if;
  if to_regprocedure('public.record_stock_movement(uuid,uuid,uuid,text,numeric,numeric,uuid,text,text,uuid)') is null then
    raise exception 'La fonction transactionnelle des mouvements est absente';
  end if;
  if to_regprocedure('public.transfer_stock(uuid,uuid,uuid,uuid,numeric,uuid,numeric,uuid,text,text)') is null then
    raise exception 'La fonction transactionnelle de transfert est absente';
  end if;
  if has_function_privilege('anon','public.record_stock_movement(uuid,uuid,uuid,text,numeric,numeric,uuid,text,text,uuid)','EXECUTE') then
    raise exception 'anon ne doit pas pouvoir enregistrer des mouvements de stock';
  end if;
end $$;
rollback;
