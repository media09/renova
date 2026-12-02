begin;
select plan(4);
select has_table('public','inventory_balances','Les soldes de stock sont matérialisés');
select has_function('public','record_stock_movement',array['uuid','uuid','uuid','text','numeric','numeric','uuid','text','text','uuid'],'La réception et la sortie utilisent une fonction transactionnelle');
select has_function('public','transfer_stock',array['uuid','uuid','uuid','uuid','numeric','uuid','numeric','uuid','text','text'],'Les transferts sont transactionnels');
select ok(not has_function_privilege('anon','public.record_stock_movement(uuid,uuid,uuid,text,numeric,numeric,uuid,text,text,uuid)','EXECUTE'),'Les mouvements ne sont pas accessibles à anon');
select * from finish();
rollback;
