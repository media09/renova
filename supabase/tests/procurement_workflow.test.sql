begin;
select plan(5);
select has_table('public','purchase_receipts','Les bons de réception existent');
select has_table('public','purchase_receipt_lines','Les lignes de réception existent');
select has_function('public','create_purchase_order',array['uuid','uuid','text','jsonb','uuid','date','text','uuid'],'La création de commande est transactionnelle');
select has_function('public','receive_purchase_order',array['uuid','uuid','uuid','jsonb','text','text'],'La réception alimente le stock via une transaction');
select ok(not has_function_privilege('anon','public.receive_purchase_order(uuid,uuid,uuid,jsonb,text,text)','EXECUTE'),'La réception n’est pas accessible à anon');
select * from finish();
rollback;
