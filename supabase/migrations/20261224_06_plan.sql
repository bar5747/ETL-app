-- סקיצה שנבנית בתוך המערכת. plan_rev מונע דריסה כששני אנשים עורכים יחד.
alter table events add column plan jsonb, add column plan_rev int not null default 0;
create function save_plan(e uuid, p jsonb, rev int) returns int language plpgsql security definer set search_path = '' as $$
declare r int;
begin
  if not public.is_lead() then raise exception 'רק מנהל או ראש צוות יכולים לערוך סקיצה'; end if;
  if jsonb_typeof(p) is distinct from 'object' or length(p::text) > 200000 then raise exception 'הסקיצה גדולה מדי'; end if;
  update public.events set plan = p, plan_rev = plan_rev + 1 where id = e and plan_rev = rev and status not in ('closed','cancelled') returning plan_rev into r;
  if r is null then raise exception 'הסקיצה השתנתה בינתיים אצל מישהו אחר, או שהאירוע נסגר'; end if;
  return r;
end $$;
revoke execute on function save_plan(uuid,jsonb,int) from public, anon, authenticated;
grant execute on function save_plan(uuid,jsonb,int) to authenticated;
