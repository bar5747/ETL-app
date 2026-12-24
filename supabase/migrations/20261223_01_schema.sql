-- ETL productions: מסד הנתונים של מערכת האירועים (Supabase / Postgres)
-- להרצה פעם אחת בפרויקט חדש וריק: SQL Editor -> הדבקה -> Run

create type user_role    as enum ('manager','lead','worker');
create type track_kind   as enum ('unit','qty','use');
create type event_status as enum ('draft','approved','picking','out','checking','closed','cancelled');
create type quote_status as enum ('draft','sent','signed','declined');
create type repair_stage as enum ('waiting','repairing','fixed','scrapped');

-- ---------- משתמשים ----------
create table profiles (
  id uuid primary key references auth.users on delete restrict,
  full_name text not null default '', role user_role not null default 'worker',
  active boolean not null default false, created_at timestamptz not null default now());
-- המשתמש הראשון שנרשם הוא המנהל. כל השאר ממתינים להפעלה על ידו.
create function on_new_user() returns trigger language plpgsql security definer set search_path = '' as $$
declare first boolean;
begin
  perform pg_advisory_xact_lock(7001);
  select not exists (select 1 from public.profiles) into first;
  insert into public.profiles(id, full_name, role, active) values (new.id, coalesce(new.raw_user_meta_data->>'full_name', new.email, ''),
    case when first then 'manager' else 'worker' end::public.user_role, first);
  return new;
end $$;
create trigger new_user after insert on auth.users for each row execute function on_new_user();

create function my_role() returns user_role language sql stable security definer set search_path = '' as
$$ select role from public.profiles where id = auth.uid() and active $$;
create function is_manager() returns boolean language sql stable set search_path = '' as $$ select coalesce(public.my_role() = 'manager', false) $$;
create function is_lead()    returns boolean language sql stable set search_path = '' as $$ select coalesce(public.my_role() in ('manager','lead'), false) $$;
create function is_staff()   returns boolean language sql stable set search_path = '' as $$ select public.my_role() is not null $$;

-- ---------- עסק ולקוחות (מנהל בלבד) ----------
create table business (id boolean primary key default true check (id), name text not null, tax_id text not null default '',
  phone text not null default '', vat numeric(5,2) not null default 18 check (vat between 0 and 100), default_terms text not null default '');
insert into business(name) values ('ETL productions');
create table staff_rates (user_id uuid primary key references profiles, per_event numeric(10,2) not null check (per_event >= 0));
create table clients (id uuid primary key default gen_random_uuid(), name text not null check (btrim(name) <> ''), phone text not null default '',
  email text not null default '', tax_id text not null default '', notes text not null default '',
  morning_client_id text unique, created_at timestamptz not null default now());

-- ---------- מלאי ----------
create table models (id uuid primary key default gen_random_uuid(), name text not null check (btrim(name) <> ''), category text not null,
  track track_kind not null default 'qty', total int not null default 0 check (total >= 0), location text not null default '',
  watts int not null default 0 check (watts >= 0), archived boolean not null default false);

-- ---------- אירועים ----------
create table events (id uuid primary key default gen_random_uuid(), name text not null check (btrim(name) <> ''), place text not null default '',
  contact text not null default '', date_from date not null, date_to date not null check (date_to >= date_from), leave_at time,
  status event_status not null default 'draft', lead_id uuid references profiles, sketch_path text, notes text not null default '',
  created_at timestamptz not null default now());
create table event_crew (event_id uuid references events on delete cascade, user_id uuid references profiles, primary key (event_id, user_id));
create table event_items (event_id uuid references events on delete cascade, model_id uuid references models, qty int not null check (qty > 0),
  picked int not null default 0, ok int not null default 0, bad int not null default 0, missing int not null default 0, fault text not null default '',
  primary key (event_id, model_id), check (picked between 0 and qty), check (ok >= 0 and bad >= 0 and missing >= 0 and ok + bad + missing <= picked));
create table repairs (id uuid primary key default gen_random_uuid(), model_id uuid not null references models, event_id uuid references events,
  qty int not null check (qty > 0), fault text not null default '', stage repair_stage not null default 'waiting', created_at timestamptz not null default now());
create table missing_items (id uuid primary key default gen_random_uuid(), model_id uuid not null references models, event_id uuid references events,
  qty int not null check (qty > 0), resolved text check (resolved in ('found','written_off')), created_at timestamptz not null default now());

-- ---------- הצעות, תשלומים והוצאות (מנהל בלבד) ----------
create table quotes (id uuid primary key default gen_random_uuid(), no int generated always as identity (start 1001) unique,
  client_id uuid not null references clients, event_id uuid unique references events, name text not null check (btrim(name) <> ''), place text not null default '',
  date_from date not null, date_to date not null check (date_to >= date_from), leave_at time, discount numeric(5,2) not null default 0 check (discount between 0 and 100),
  deposit numeric(5,2) not null default 30 check (deposit between 0 and 100), vat numeric(5,2) not null check (vat between 0 and 100),
  valid_until date not null, terms text not null default '', status quote_status not null default 'draft', token_hash bytea unique,
  created_at timestamptz not null default now());
create table quote_lines (id uuid primary key default gen_random_uuid(), quote_id uuid not null references quotes on delete cascade, pos int not null default 0,
  title text not null check (btrim(title) <> ''), qty numeric(10,2) not null check (qty > 0), price numeric(12,2) not null check (price >= 0));
create table quote_signatures (quote_id uuid primary key references quotes, signer text not null, signature_png text not null, document jsonb not null,
  document_sha256 text not null, user_agent text, signed_at timestamptz not null default now());
create table payments (id uuid primary key default gen_random_uuid(), quote_id uuid not null references quotes, amount numeric(12,2) not null check (amount > 0),
  method text not null, paid_on date not null default current_date, created_at timestamptz not null default now());
create table expenses (id uuid primary key default gen_random_uuid(), event_id uuid references events, title text not null, amount numeric(12,2) not null check (amount > 0),
  spent_on date not null default current_date, morning_expense_id text unique);
-- כל מסמך שמופק במורנינג נרשם כאן. request_key מונע הפקה כפולה.
create table morning_documents (id uuid primary key default gen_random_uuid(), quote_id uuid not null references quotes, payment_id uuid unique references payments,
  request_key uuid not null unique default gen_random_uuid(), doc_type int not null, status text not null default 'pending' check (status in ('pending','issued','failed')),
  morning_id text unique, doc_number text, url text, error text, created_at timestamptz not null default now());
create table audit_log (id bigint generated always as identity primary key, at timestamptz not null default now(), who uuid, tbl text not null, action text not null, old_row jsonb, new_row jsonb);

create function quote_totals(q uuid) returns table(net numeric, vat numeric, total numeric, deposit numeric) language sql stable set search_path = '' as $$
  with s as (select x.vat v, x.deposit d, round(coalesce(sum(round(l.qty*l.price,2)),0) * (1 - x.discount/100), 2) n
    from public.quotes x left join public.quote_lines l on l.quote_id = x.id where x.id = q group by x.id)
  select n, round(n*v/100,2), n + round(n*v/100,2), round((n + round(n*v/100,2))*d/100,2) from s $$;

-- ---------- זמינות ----------
create function available(m uuid, a date, b date, skip uuid default null) returns int language sql stable security definer set search_path = '' as $$
  select case when not public.is_staff() then null else (select total from public.models where id = m)
   - coalesce((select sum(qty) from public.repairs where model_id = m and stage in ('waiting','repairing')),0)::int
   - coalesce((select sum(qty) from public.missing_items where model_id = m and resolved is null),0)::int
   - coalesce((select max(used) from (select d, sum(case when e.status in ('out','checking') then i.picked else i.qty end) used
       from generate_series(a, b, interval '1 day') d
       join public.events e on e.status in ('approved','picking','out','checking') and e.id is distinct from skip
         and d::date between e.date_from and case when e.status in ('out','checking') then greatest(e.date_to, current_date) else e.date_to end
       join public.event_items i on i.event_id = e.id and i.model_id = m group by d) t),0)::int end $$;

-- ---------- פעולות על אירוע ----------
create function approve_event(e uuid) returns void language plpgsql security definer set search_path = '' as $$
declare ev public.events; bad text;
begin
  if not public.is_manager() then raise exception 'רק מנהל יכול לאשר אירוע'; end if;
  perform pg_advisory_xact_lock(7002);
  select * into ev from public.events where id = e for update;
  if ev.status is distinct from 'draft' then raise exception 'אפשר לאשר רק טיוטה'; end if;
  if not exists (select 1 from public.event_items where event_id = e) then raise exception 'לא נבחר ציוד'; end if;
  select string_agg(m.name, ', ') into bad from public.event_items i join public.models m on m.id = i.model_id
    where i.event_id = e and i.qty > public.available(i.model_id, ev.date_from, ev.date_to, e);
  if bad is not null then raise exception 'חסר ציוד: %', bad; end if;
  update public.events set status = 'approved' where id = e;
end $$;

create function reopen_event(e uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_manager() then raise exception 'רק מנהל'; end if;
  update public.events set status = 'draft' where id = e and status in ('approved','picking');
  if not found then raise exception 'אי אפשר להחזיר לטיוטה אירוע שכבר יצא'; end if;
  update public.event_items set picked = 0 where event_id = e;
end $$;

create function cancel_event(e uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_manager() then raise exception 'רק מנהל'; end if;
  update public.events set status = 'cancelled' where id = e and status in ('draft','approved','picking');
  if not found then raise exception 'אי אפשר לבטל אירוע שכבר יצא'; end if;
end $$;

create function on_event(e uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select public.is_lead() or (public.is_staff() and exists (select 1 from public.event_crew where event_id = e and user_id = auth.uid())) $$;

create function start_picking(e uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.on_event(e) then raise exception 'אין הרשאה לאירוע הזה'; end if;
  update public.events set status = 'picking' where id = e and status = 'approved';
  if not found then raise exception 'האירוע לא מאושר'; end if;
end $$;

create function set_picked(e uuid, m uuid, n int) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.on_event(e) then raise exception 'אין הרשאה לאירוע הזה'; end if;
  perform 1 from public.events where id = e and status = 'picking' for update;
  if not found then raise exception 'האירוע לא בהכנה'; end if;
  update public.event_items set picked = n where event_id = e and model_id = m;
  if not found then raise exception 'הפריט לא באירוע'; end if;
end $$;

create function send_out(e uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_lead() then raise exception 'רק ראש צוות או מנהל'; end if;
  update public.events set status = 'out' where id = e and status = 'picking' and exists (select 1 from public.event_items where event_id = e and picked > 0);
  if not found then raise exception 'אין ציוד מוכן ליציאה'; end if;
end $$;

create function start_return(e uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.on_event(e) then raise exception 'אין הרשאה לאירוע הזה'; end if;
  update public.events set status = 'checking' where id = e and status = 'out';
  if not found then raise exception 'האירוע לא בשטח'; end if;
end $$;

create function set_return(e uuid, m uuid, n_ok int, n_bad int, n_missing int, f text default '') returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.on_event(e) then raise exception 'אין הרשאה לאירוע הזה'; end if;
  perform 1 from public.events where id = e and status = 'checking' for update;
  if not found then raise exception 'האירוע לא בבדיקת החזרה'; end if;
  update public.event_items set ok = n_ok, bad = n_bad, missing = n_missing, fault = coalesce(f,'') where event_id = e and model_id = m;
  if not found then raise exception 'הפריט לא באירוע'; end if;
end $$;

create function close_event(e uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_lead() then raise exception 'רק ראש צוות או מנהל'; end if;
  perform pg_advisory_xact_lock(7002);
  perform 1 from public.events where id = e and status = 'checking' for update;
  if not found then raise exception 'האירוע לא בבדיקת החזרה'; end if;
  if exists (select 1 from public.event_items i join public.models m on m.id = i.model_id where i.event_id = e and m.track <> 'use' and i.ok+i.bad+i.missing <> i.picked)
    then raise exception 'יש ציוד שעוד לא נבדק'; end if;
  update public.models m set total = m.total - (i.picked - i.ok) from public.event_items i where i.event_id = e and i.model_id = m.id and m.track = 'use';
  insert into public.repairs(model_id, event_id, qty, fault) select i.model_id, e, i.bad, i.fault from public.event_items i join public.models m on m.id = i.model_id where i.event_id = e and i.bad > 0 and m.track <> 'use';
  insert into public.missing_items(model_id, event_id, qty) select i.model_id, e, i.missing from public.event_items i join public.models m on m.id = i.model_id where i.event_id = e and i.missing > 0 and m.track <> 'use';
  update public.events set status = 'closed' where id = e;
end $$;

create function set_repair(r uuid, s public.repair_stage) returns void language plpgsql security definer set search_path = '' as $$
declare x public.repairs;
begin
  if not public.is_manager() then raise exception 'רק מנהל'; end if;
  select * into x from public.repairs where id = r and stage in ('waiting','repairing') for update;
  if not found then raise exception 'התיקון כבר נסגר'; end if;
  update public.repairs set stage = s where id = r;
  if s = 'scrapped' then update public.models set total = total - x.qty where id = x.model_id; end if;
end $$;

create function resolve_missing(r uuid, how text) returns void language plpgsql security definer set search_path = '' as $$
declare x public.missing_items;
begin
  if not public.is_manager() then raise exception 'רק מנהל'; end if;
  update public.missing_items set resolved = how where id = r and resolved is null returning * into x;
  if not found then raise exception 'כבר טופל'; end if;
  if how = 'written_off' then update public.models set total = total - x.qty where id = x.model_id; end if;
end $$;

-- ---------- שליחה וחתימה ----------
create function send_quote(q uuid) returns text language plpgsql security definer set search_path = '' as $$
declare t text := replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''); x public.quotes;
begin
  if not public.is_manager() then raise exception 'רק מנהל'; end if;
  select * into x from public.quotes where id = q for update;
  if x.status is null or x.status not in ('draft','sent') then raise exception 'אי אפשר לשלוח את ההצעה הזאת'; end if;
  if btrim(x.terms) = '' or x.terms like '%להשלים%' then raise exception 'צריך להשלים את התנאים לפני שליחה'; end if;
  if x.valid_until < current_date then raise exception 'תוקף ההצעה עבר'; end if;
  if (select total from public.quote_totals(q)) <= 0 then raise exception 'אין מחיר בהצעה'; end if;
  update public.quotes set status = 'sent', token_hash = sha256(convert_to(t,'UTF8')) where id = q;
  return t;  -- מוצג פעם אחת. במסד נשמר רק הגיבוב שלו.
end $$;

create function quote_document(q uuid) returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('no',x.no,'name',x.name,'place',x.place,'from',x.date_from,'to',x.date_to,'valid_until',x.valid_until,'terms',x.terms,'discount',x.discount,'vat_rate',x.vat,'deposit_rate',x.deposit,
    'client',jsonb_build_object('name',c.name,'tax_id',c.tax_id),'business',(select jsonb_build_object('name',b.name,'tax_id',b.tax_id,'phone',b.phone) from public.business b),
    'lines',(select jsonb_agg(jsonb_build_object('title',l.title,'qty',l.qty,'price',l.price) order by l.pos,l.id) from public.quote_lines l where l.quote_id = x.id),
    'totals',(select to_jsonb(t) from public.quote_totals(x.id) t)) from public.quotes x join public.clients c on c.id = x.client_id where x.id = q $$;

create function public_quote(token text) returns jsonb language sql stable security definer set search_path = '' as $$
  select case when s.quote_id is not null then jsonb_build_object('status','signed','document',s.document,'signer',s.signer,'signed_at',s.signed_at)
              when x.valid_until < current_date then jsonb_build_object('status','expired')
              else jsonb_build_object('status','open','document',public.quote_document(x.id)) end
  from public.quotes x left join public.quote_signatures s on s.quote_id = x.id
  where x.token_hash = sha256(convert_to(token,'UTF8')) and x.status in ('sent','signed') $$;

-- seen_total: הסכום שהלקוח ראה. אם ההצעה השתנתה בינתיים, החתימה נדחית.
create function sign_quote(token text, signer text, signature_png text, seen_total numeric, user_agent text default null) returns void language plpgsql security definer set search_path = '' as $$
declare x public.quotes; doc jsonb; ev uuid;
begin
  select * into x from public.quotes where token_hash = sha256(convert_to(token,'UTF8')) for update;
  if not found or x.status <> 'sent' then raise exception 'הקישור לא פעיל'; end if;
  if x.valid_until < current_date then raise exception 'תוקף ההצעה עבר'; end if;
  if length(btrim(coalesce(signer,''))) not between 2 and 120 then raise exception 'חסר שם מלא'; end if;
  if signature_png is null or signature_png !~ '^data:image/png;base64,[A-Za-z0-9+/=]+$' or length(signature_png) not between 200 and 400000 then raise exception 'חסרה חתימה'; end if;
  doc := public.quote_document(x.id);
  if (doc->'totals'->>'total')::numeric is distinct from seen_total then raise exception 'ההצעה התעדכנה, צריך לרענן'; end if;
  insert into public.quote_signatures(quote_id, signer, signature_png, document, document_sha256, user_agent)
    values (x.id, btrim(signer), signature_png, doc, encode(sha256(convert_to(doc::text || signature_png,'UTF8')),'hex'), left(user_agent,300));
  ev := x.event_id;
  if ev is null then insert into public.events(name, place, contact, date_from, date_to, leave_at)
    select x.name, x.place, c.name, x.date_from, x.date_to, x.leave_at from public.clients c where c.id = x.client_id returning id into ev; end if;
  update public.quotes set status = 'signed', event_id = ev where id = x.id;
end $$;

-- הצעה שנשלחה או נחתמה לא נערכת. חתימה לא משתנה ולא נמחקת לעולם.
create function guard_quote() returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'DELETE' then if old.status <> 'draft' then raise exception 'אפשר למחוק רק טיוטה'; end if; return old; end if;
  if old.status = 'signed' then raise exception 'הצעה חתומה נעולה'; end if;
  if new.status = 'signed' and not exists (select 1 from public.quote_signatures where quote_id = old.id) then raise exception 'אי אפשר לסמן חתומה בלי חתימה'; end if;
  if old.status = 'sent' and (to_jsonb(new) - array['status','token_hash','event_id']) is distinct from (to_jsonb(old) - array['status','token_hash','event_id']) then raise exception 'צריך להחזיר לטיוטה לפני עריכה'; end if;
  if new.status = 'draft' then new.token_hash := null; end if;
  return new;
end $$;
create trigger guard before update or delete on quotes for each row execute function guard_quote();
create function guard_line() returns trigger language plpgsql set search_path = '' as $$
begin
  if exists (select 1 from public.quotes where id in (case when tg_op <> 'INSERT' then old.quote_id end, case when tg_op <> 'DELETE' then new.quote_id end) and status <> 'draft')
    then raise exception 'אפשר לערוך שורות רק בטיוטה'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
create trigger guard before insert or update or delete on quote_lines for each row execute function guard_line();
create function never() returns trigger language plpgsql set search_path = '' as $$ begin raise exception 'הרשומה נעולה'; end $$;
create trigger locked before update or delete on quote_signatures for each row execute function never();
create trigger locked before update or delete on audit_log for each row execute function never();

create function guard_payment() returns trigger language plpgsql set search_path = '' as $$
begin
  perform 1 from public.quotes where id = new.quote_id and status = 'signed' for update;
  if not found then raise exception 'תשלום נרשם רק להצעה חתומה'; end if;
  if (select coalesce(sum(amount),0) from public.payments where quote_id = new.quote_id and id <> new.id) + new.amount > (select total from public.quote_totals(new.quote_id))
    then raise exception 'הסכום גבוה מהיתרה'; end if;
  return new;
end $$;
create trigger guard before insert or update on payments for each row execute function guard_payment();
-- ציוד ותאריכים נערכים רק כשהאירוע טיוטה, כדי שהשריון יישאר נכון
create function guard_item() returns trigger language plpgsql set search_path = '' as $$
begin
  if exists (select 1 from public.events where id in (case when tg_op <> 'INSERT' then old.event_id end, case when tg_op <> 'DELETE' then new.event_id end) and status <> 'draft')
     and not (tg_op = 'UPDATE' and new.qty = old.qty and new.model_id = old.model_id and new.event_id = old.event_id)
    then raise exception 'אפשר לשנות ציוד רק בטיוטה'; end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
create trigger guard before insert or update or delete on event_items for each row execute function guard_item();
create function guard_event() returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'DELETE' then if old.status <> 'draft' then raise exception 'אפשר למחוק רק טיוטה'; end if; return old; end if;
  if old.status <> 'draft' and (new.date_from, new.date_to) is distinct from (old.date_from, old.date_to) then raise exception 'צריך להחזיר לטיוטה כדי לשנות תאריכים'; end if;
  return new;
end $$;
create trigger guard before update or delete on events for each row execute function guard_event();

create function log_change() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.audit_log(who, tbl, action, old_row, new_row) values (auth.uid(), tg_table_name, tg_op,
    case when tg_op <> 'INSERT' then to_jsonb(old) - 'token_hash' end, case when tg_op <> 'DELETE' then to_jsonb(new) - 'token_hash' end);
  return null;
end $$;
do $$ declare t text; begin
  foreach t in array array['models','events','event_items','repairs','missing_items','quotes','payments','expenses','profiles','morning_documents'] loop
    execute format('create trigger audit after insert or update or delete on public.%I for each row execute function public.log_change()', t);
  end loop; end $$;

-- ---------- הרשאות ----------
do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
  foreach t in array array['clients','models','events','event_crew','event_items','quotes','quote_lines','payments','expenses','staff_rates','business'] loop
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('create policy manager_all on public.%I for all to authenticated using (public.is_manager()) with check (public.is_manager())', t);
  end loop;
  foreach t in array array['repairs','missing_items','quote_signatures','morning_documents','audit_log'] loop
    execute format('grant select on public.%I to authenticated', t);
    execute format('create policy manager_read on public.%I for select to authenticated using (public.is_manager())', t);
  end loop;
  foreach t in array array['models','events','event_crew','event_items'] loop
    execute format('create policy staff_read on public.%I for select to authenticated using (public.is_staff())', t);
  end loop; end $$;
-- עמודות הסטטוס והסימונים משתנות רק דרך הפונקציות
revoke insert, update on events, event_items, quotes from authenticated;
grant insert (name,place,contact,date_from,date_to,leave_at,lead_id,sketch_path,notes), update (name,place,contact,date_from,date_to,leave_at,lead_id,sketch_path,notes) on events to authenticated;
grant insert (event_id,model_id,qty), update (qty) on event_items to authenticated;
grant insert (client_id,event_id,name,place,date_from,date_to,leave_at,discount,deposit,vat,valid_until,terms), update (client_id,event_id,name,place,date_from,date_to,leave_at,discount,deposit,vat,valid_until,terms) on quotes to authenticated;
revoke select on quotes from authenticated;
grant select (id,no,client_id,event_id,name,place,date_from,date_to,leave_at,discount,deposit,vat,valid_until,terms,status,created_at) on quotes to authenticated;
grant select on profiles to authenticated;
grant update (full_name, role, active) on profiles to authenticated;
create policy read_team on profiles for select to authenticated using (id = auth.uid() or public.is_staff());
create policy manage_team on profiles for update to authenticated using (public.is_manager() and id <> auth.uid()) with check (public.is_manager());

create function set_quote_status(q uuid, s public.quote_status) returns void language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_manager() then raise exception 'רק מנהל'; end if;
  if s not in ('draft','declined') then raise exception 'סטטוס לא חוקי'; end if;
  update public.quotes set status = s where id = q and status in ('sent','declined');
  if not found then raise exception 'אי אפשר לשנות את ההצעה הזאת'; end if;
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function my_role(), is_manager(), is_lead(), is_staff(), on_event(uuid), quote_totals(uuid), available(uuid,date,date,uuid), approve_event(uuid), reopen_event(uuid), cancel_event(uuid), start_picking(uuid),
  set_picked(uuid,uuid,int), send_out(uuid), start_return(uuid), set_return(uuid,uuid,int,int,int,text), close_event(uuid), set_repair(uuid,repair_stage), resolve_missing(uuid,text),
  send_quote(uuid), set_quote_status(uuid,quote_status) to authenticated;
grant execute on function public_quote(text), sign_quote(text,text,text,numeric,text) to anon, authenticated;
