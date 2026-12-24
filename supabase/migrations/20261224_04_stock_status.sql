create function stock_status(a date, b date, skip uuid default null) returns table(model_id uuid, free int, in_repair int, missing int)
language sql stable security definer set search_path = '' as $$
  select m.id, public.available(m.id, a, b, skip),
    coalesce((select sum(r.qty) from public.repairs r where r.model_id = m.id and r.stage in ('waiting','repairing')),0)::int,
    coalesce((select sum(x.qty) from public.missing_items x where x.model_id = m.id and x.resolved is null),0)::int
  from public.models m where not m.archived and public.is_staff() $$;
revoke execute on function stock_status(date,date,uuid) from public, anon, authenticated;
grant execute on function stock_status(date,date,uuid) to authenticated;
