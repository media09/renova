begin;
select plan(2);
select has_table('public','site_tasks','Les tâches de chantier existent');
select ok(
 exists(
  select 1 from pg_constraint c
  join pg_class t on t.oid=c.conrelid
  join pg_namespace n on n.oid=t.relnamespace
  join pg_class r on r.oid=c.confrelid
  join pg_namespace rn on rn.oid=r.relnamespace
  where n.nspname='public' and t.relname='site_tasks' and c.contype='f'
    and rn.nspname='public' and r.relname='construction_sites'
    and (select count(*) from unnest(c.conkey) as cols(attnum)
         join pg_attribute a on a.attrelid=t.oid and a.attnum=cols.attnum)=2
 ),
 'La tâche lie le chantier et son organisation par une clé étrangère composite'
);
select * from finish();
rollback;
