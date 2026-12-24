-- שמירת הצעה שלמה (פרטים, שורות ולקוח חדש אם צריך) בפעולה אחת. רק טיוטה.
create function save_quote(q_id uuid, q jsonb, lines jsonb, new_client jsonb default null) returns uuid language plpgsql security definer set search_path = '' as $$
declare id_ uuid := q_id; st public.quote_status; c uuid := nullif(q->>'client_id','')::uuid;
begin
  if not public.is_manager() then raise exception 'רק מנהל יכול לשמור הצעה'; end if;
  if btrim(coalesce(q->>'name','')) = '' then raise exception 'חסר שם לאירוע'; end if;
  if (q->>'date_to')::date < (q->>'date_from')::date then raise exception 'תאריך החזרה צריך להיות אחרי היציאה'; end if;
  if jsonb_array_length(lines) not between 1 and 100 then raise exception 'צריך לפחות שורה אחת'; end if;
  if c is null then
    if btrim(coalesce(new_client->>'name','')) = '' then raise exception 'חסר שם לקוח'; end if;
    insert into public.clients(name, phone, email, tax_id) values (btrim(new_client->>'name'), coalesce(new_client->>'phone',''), coalesce(new_client->>'email',''), coalesce(new_client->>'tax_id','')) returning id into c;
  end if;
  if id_ is null then
    insert into public.quotes(client_id, name, date_from, date_to, valid_until, vat) values (c, btrim(q->>'name'), (q->>'date_from')::date, (q->>'date_to')::date, (q->>'valid_until')::date, (select vat from public.business)) returning id into id_;
  else
    select status into st from public.quotes where id = id_ for update;
    if st is distinct from 'draft' then raise exception 'אפשר לערוך רק טיוטה'; end if;
  end if;
  update public.quotes set client_id = c, name = btrim(q->>'name'), place = coalesce(q->>'place',''), date_from = (q->>'date_from')::date, date_to = (q->>'date_to')::date, leave_at = nullif(q->>'leave_at','')::time,
    discount = (q->>'discount')::numeric, deposit = (q->>'deposit')::numeric, vat = (select b.vat from public.business b), valid_until = (q->>'valid_until')::date, terms = coalesce(q->>'terms','') where id = id_;
  delete from public.quote_lines where quote_id = id_;
  insert into public.quote_lines(quote_id, pos, title, qty, price) select id_, n, btrim(l->>'title'), (l->>'qty')::numeric, (l->>'price')::numeric from jsonb_array_elements(lines) with ordinality t(l, n);
  return id_;
end $$;

create function list_quotes() returns jsonb language sql stable security definer set search_path = '' as $$
  select case when public.is_manager() then coalesce((select jsonb_agg(to_jsonb(v) order by v.no desc) from (
    select x.id, x.no, x.client_id, c.name client, x.event_id, x.name, x.status, x.date_from, x.valid_until, t.total, s.signer, s.signed_at
    from public.quotes x join public.clients c on c.id = x.client_id cross join lateral public.quote_totals(x.id) t left join public.quote_signatures s on s.quote_id = x.id
    order by x.no desc limit 300) v), '[]') end $$;

revoke execute on function save_quote(uuid,jsonb,jsonb,jsonb), list_quotes() from public, anon, authenticated;
grant execute on function save_quote(uuid,jsonb,jsonb,jsonb), list_quotes() to authenticated;

-- הלקוח שחתם יכול לראות את החתימה שלו בעותק
create function public_signature(token text) returns text language sql stable security definer set search_path = '' as $$
  select s.signature_png from public.quotes x join public.quote_signatures s on s.quote_id = x.id where x.token_hash = sha256(convert_to(token,'UTF8')) $$;
revoke execute on function public_signature(text) from public, anon, authenticated;
grant execute on function public_signature(text) to anon, authenticated;
