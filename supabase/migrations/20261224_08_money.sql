-- שכר לפי אירוע. נשמר בסגירה, כדי ששינוי תעריף לא ישנה אירועים ישנים. גלוי למנהל בלבד.
create table event_pay (event_id uuid references events on delete cascade, user_id uuid references profiles, amount numeric(10,2) not null check (amount >= 0), primary key (event_id, user_id));
alter table event_pay enable row level security;
revoke all on event_pay from anon, authenticated;
grant select, insert, update, delete on event_pay to authenticated;
create policy manager_all on event_pay for all to authenticated using (public.is_manager()) with check (public.is_manager());
create trigger audit after insert or update or delete on event_pay for each row execute function log_change();
create trigger audit after insert or update or delete on staff_rates for each row execute function log_change();

create function keep_pay() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.event_pay(event_id, user_id, amount) select c.event_id, c.user_id, r.per_event from public.event_crew c join public.staff_rates r using (user_id) where c.event_id = new.id on conflict do nothing;
  return null;
end $$;
create trigger keep_pay after update on events for each row when (new.status = 'closed' and old.status <> 'closed') execute function keep_pay();

-- כל נתוני הכסף בקריאה אחת. מנהל בלבד. רווח מחושב לפני מע״מ.
create function money() returns jsonb language sql stable security definer set search_path = '' as $$
  select case when public.is_manager() then jsonb_build_object(
    'quotes', (select coalesce(jsonb_agg(to_jsonb(v) order by v.date_from desc), '[]') from (
      select x.id, x.no, x.name, c.name client, x.event_id, x.date_from, t.net, t.total, t.deposit, coalesce((select sum(p.amount) from public.payments p where p.quote_id = x.id), 0) paid
      from public.quotes x join public.clients c on c.id = x.client_id cross join lateral public.quote_totals(x.id) t where x.status = 'signed') v),
    'events', (select coalesce(jsonb_agg(to_jsonb(v) order by v.date_from desc), '[]') from (
      select e.id, e.name, e.date_from, e.status,
        coalesce((select sum(coalesce(p.amount, r.per_event, 0)) from public.event_crew c left join public.event_pay p using (event_id, user_id) left join public.staff_rates r on r.user_id = c.user_id where c.event_id = e.id), 0) crew,
        (select count(*) from public.event_crew c left join public.event_pay p using (event_id, user_id) left join public.staff_rates r on r.user_id = c.user_id where c.event_id = e.id and p.amount is null and r.per_event is null) unrated,
        coalesce((select sum(x.amount) from public.expenses x where x.event_id = e.id), 0) costs
      from public.events e where e.status <> 'cancelled' order by e.date_from desc limit 200) v),
    'payments', (select coalesce(jsonb_agg(to_jsonb(v)), '[]') from (select p.id, p.quote_id, p.amount, p.method, p.paid_on, exists (select 1 from public.morning_documents d where d.payment_id = p.id) doc from public.payments p order by p.paid_on desc, p.created_at desc limit 500) v),
    'expenses', (select coalesce(jsonb_agg(to_jsonb(v)), '[]') from (select x.id, x.event_id, x.title, x.amount, x.spent_on from public.expenses x order by x.spent_on desc limit 500) v),
    'rates', (select coalesce(jsonb_object_agg(user_id, per_event), '{}') from public.staff_rates),
    'pay', (select coalesce(jsonb_agg(to_jsonb(p)), '[]') from public.event_pay p)) end $$;
revoke execute on function keep_pay(), money() from public, anon, authenticated;
grant execute on function money() to authenticated;
