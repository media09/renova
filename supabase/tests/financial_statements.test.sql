begin;
select plan(5);
select has_function('public','get_trial_balance',array['uuid','date','date'],'La balance générale est disponible via RPC');
select has_function('public','get_income_statement',array['uuid','date','date'],'Le compte de résultat est disponible via RPC');
select has_function('public','get_balance_sheet',array['uuid','date'],'Le bilan est disponible via RPC');
select has_function('public','get_cash_flow',array['uuid','date','date'],'Le tableau de trésorerie est disponible via RPC');
select ok(not has_function_privilege('anon','public.get_balance_sheet(uuid,date)','EXECUTE'),'Les états financiers ne sont pas accessibles à anon');
select * from finish();
rollback;
