-- שמירת אירוע שלם (פרטים, ציוד וצוות) בפעולה אחת. רק טיוטה.
create function save_event(e_id uuid, e jsonb, items jsonb, crew uuid[]) returns uuid language plpgsql security definer set search_path = '' as $$
declare id_ uuid := e_id; st public.event_status; lead_ uuid := nullif(e->>'lead_id','')::uuid;
begin
  if not public.is_manager() then raise exception 'רק מנהל יכול לשמור אירוע'; end if;
  if btrim(coalesce(e->>'name','')) = '' then raise exception 'חסר שם לאירוע'; end if;
  if (e->>'date_to')::date < (e->>'date_from')::date then raise exception 'תאריך החזרה צריך להיות אחרי היציאה'; end if;
  if id_ is null then
    insert into public.events(name, date_from, date_to) values (btrim(e->>'name'), (e->>'date_from')::date, (e->>'date_to')::date) returning id into id_;
  else
    select status into st from public.events where id = id_ for update;
    if st is distinct from 'draft' then raise exception 'אפשר לערוך רק טיוטה'; end if;
  end if;
  update public.events set name = btrim(e->>'name'), place = coalesce(e->>'place',''), contact = coalesce(e->>'contact',''), date_from = (e->>'date_from')::date, date_to = (e->>'date_to')::date,
    leave_at = nullif(e->>'leave_at','')::time, lead_id = lead_, notes = coalesce(e->>'notes',''), sketch_path = nullif(e->>'sketch_path','') where id = id_;
  delete from public.event_items where event_id = id_;
  insert into public.event_items(event_id, model_id, qty) select id_, (i->>'model_id')::uuid, (i->>'qty')::int from jsonb_array_elements(items) i;
  delete from public.event_crew where event_id = id_;
  insert into public.event_crew(event_id, user_id) select distinct id_, u from unnest(crew || lead_) u where u is not null;
  return id_;
end $$;

-- רשימת האירועים למסך הראשי. טיוטות ומבוטלים גלויים למנהל בלבד.
create function list_events() returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(to_jsonb(v) order by v.date_from, v.leave_at), '[]') from (
    select e.id, e.name, e.place, e.contact, e.date_from, e.date_to, e.leave_at, e.status, e.lead_id, e.sketch_path, e.notes,
      (select count(*) from public.event_items i where i.event_id = e.id) kinds,
      (select count(*) from public.event_items i where i.event_id = e.id and i.picked >= i.qty) ready,
      (select coalesce(sum(i.picked),0) from public.event_items i where i.event_id = e.id) out_qty,
      (select coalesce(jsonb_agg(c.user_id),'[]') from public.event_crew c where c.event_id = e.id) crew
    from public.events e where public.is_staff() and (public.is_manager() or e.status not in ('draft','cancelled'))
      and (e.status not in ('closed','cancelled') or e.id in (select x.id from public.events x where x.status in ('closed','cancelled') order by x.date_from desc limit 60))) v $$;

revoke execute on function save_event(uuid,jsonb,jsonb,uuid[]), list_events() from public, anon, authenticated;
grant execute on function save_event(uuid,jsonb,jsonb,uuid[]), list_events() to authenticated;

-- סקיצות: אחסון פרטי. הצוות רואה, המנהל מעלה.
insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types) values ('sketches','sketches',false,8388608,array['image/jpeg','image/png','image/webp','application/pdf']);
create policy sketches_read on storage.objects for select to authenticated using (bucket_id = 'sketches' and public.is_staff());
create policy sketches_add on storage.objects for insert to authenticated with check (bucket_id = 'sketches' and public.is_manager());
create policy sketches_delete on storage.objects for delete to authenticated using (bucket_id = 'sketches' and public.is_manager());

-- עדכונים חיים בין טלפונים
alter publication supabase_realtime add table public.events, public.event_items;
