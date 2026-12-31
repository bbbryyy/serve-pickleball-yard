-- Paddle and ball rentals, and GCash as the only e-wallet.
--
-- Rentals are POS items of kind 'rental': a flat price per piece, no stock count, no cost and no
-- hours. They are sold, cancelled and counted at closing like any sale, but reported with court
-- rentals and open play (report_summary.gear) instead of with the store.
--
-- Maya is no longer accepted. Past Maya payments stay as they are and still show in reports.

-- ---------------------------------------------------------------- rental items

alter table public.store_items drop constraint store_items_kind_check;
alter table public.store_items add constraint store_items_kind_check check (kind in ('shelf', 'made_to_order', 'rental'));

-- starting prices; the owner edits them in Inventory
insert into public.store_items (name, kind, price, serving_cost, sort_order)
values ('Paddle rental', 'rental', 100, 0, -2), ('Ball rental', 'rental', 50, 0, -1)
on conflict (name) do nothing;

-- same as before, plus rentals (cost is always 0)
create or replace function public.admin_save_store_item(
  p_id uuid, p_name text, p_kind text, p_price int, p_cost numeric, p_low_stock_at int,
  p_in_stock int, p_description text, p_image_path text, p_active boolean, p_sort int
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare i public.store_items; v_id uuid; v_on_hand int;
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  if p_cost is not null and p_cost < 0 then raise exception 'invalid_cost'; end if;
  if p_in_stock is not null and p_in_stock < 0 then raise exception 'stock_below_zero'; end if;

  if p_id is null then
    if p_kind = 'made_to_order' and p_cost is null then raise exception 'invalid_cost'; end if;
    insert into public.store_items (name, kind, price, serving_cost, low_stock_at, avg_cost, description,
                                    image_path, active, sort_order)
    values (trim(p_name), p_kind, p_price,
            case when p_kind = 'made_to_order' then p_cost when p_kind = 'rental' then 0 end,
            case when p_kind = 'shelf' then p_low_stock_at end,
            case when p_kind = 'shelf' then coalesce(p_cost, 0) else 0 end,
            nullif(trim(p_description), ''), nullif(p_image_path, ''),
            coalesce(p_active, true), coalesce(p_sort, 0))
    returning id into v_id;
    if p_kind = 'shelf' and coalesce(p_in_stock, 0) > 0 then
      insert into public.store_stock_moves (item_id, kind, qty, total_cost, paid_from, created_by)
      values (v_id, 'opening', p_in_stock, round(p_in_stock * coalesce(p_cost, 0), 2), 'owner', auth.uid());
    end if;
  else
    select * into i from public.store_items where id = p_id for update;
    if not found then raise exception 'not_found'; end if;
    update public.store_items
       set name = trim(p_name), price = p_price,
           serving_cost = case when kind = 'made_to_order' then coalesce(p_cost, serving_cost) when kind = 'rental' then 0 end,
           low_stock_at = case when kind = 'shelf' then p_low_stock_at end,
           avg_cost = case when kind = 'shelf' and p_cost is not null then round(p_cost, 2) else avg_cost end,
           description = nullif(trim(p_description), ''),
           image_path = coalesce(nullif(p_image_path, ''), image_path),
           active = coalesce(p_active, true), sort_order = coalesce(p_sort, 0)
     where id = i.id;
    v_id := i.id;
    if i.kind = 'shelf' and p_in_stock is not null then
      v_on_hand := public.store_on_hand(i.id);
      if p_in_stock <> v_on_hand then
        insert into public.store_stock_moves (item_id, kind, qty, unit_cost, reason, created_by)
        values (i.id, 'correction', p_in_stock - v_on_hand, coalesce(round(p_cost, 2), i.avg_cost), 'count fix', auth.uid());
      end if;
    end if;
  end if;

  insert into public.audit_log (actor_id, action, detail)
  values (auth.uid(), 'store_item_saved', jsonb_build_object('item_id', v_id, 'price', p_price, 'cost', p_cost, 'in_stock', p_in_stock));
  return v_id;
end $$;

-- ---------------------------------------------------------------- closing the day

-- same totals as before; rentals get their own line in the breakdown
create or replace function public.store_day_expected(p_date date) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  s public.settings;
  st jsonb; gr jsonb; cw jsonb; ow jsonb; oc jsonb; oo jsonb; v_out int;
begin
  if not public.is_staff() then raise exception 'forbidden'; end if;
  select * into s from public.settings;

  select jsonb_build_object(
           'cash',  coalesce(sum(l.line_total) filter (where ss.payment_method = 'cash'), 0),
           'gcash', coalesce(sum(l.line_total) filter (where ss.payment_method = 'gcash'), 0),
           'maya',  coalesce(sum(l.line_total) filter (where ss.payment_method = 'maya'), 0))
    into st
    from public.store_sales ss
    join public.store_sale_lines l on l.sale_id = ss.id
    join public.store_items i on i.id = l.item_id
   where ss.service_date = p_date and ss.status = 'completed' and i.kind <> 'rental';

  select jsonb_build_object(
           'cash',  coalesce(sum(l.line_total) filter (where ss.payment_method = 'cash'), 0),
           'gcash', coalesce(sum(l.line_total) filter (where ss.payment_method = 'gcash'), 0),
           'maya',  coalesce(sum(l.line_total) filter (where ss.payment_method = 'maya'), 0))
    into gr
    from public.store_sales ss
    join public.store_sale_lines l on l.sale_id = ss.id
    join public.store_items i on i.id = l.item_id
   where ss.service_date = p_date and ss.status = 'completed' and i.kind = 'rental';

  select jsonb_build_object(
           'cash',  coalesce(sum(total_amount) filter (where coalesce(payment_method, 'cash') = 'cash'), 0),
           'gcash', coalesce(sum(total_amount) filter (where payment_method = 'gcash'), 0),
           'maya',  coalesce(sum(total_amount) filter (where payment_method = 'maya'), 0))
    into cw from public.bookings b
   where b.source = 'walk_in' and b.status = 'confirmed'
     -- paid at the desk when they play, so counted on the play date (phone reservations too)
     and (public.service_slot((select min(bs.slot_start) from public.booking_slots bs where bs.booking_id = b.id), s)).service_date = p_date;

  select jsonb_build_object(
           'cash',  coalesce(sum(total_amount) filter (where payment_method = 'cash'), 0),
           'gcash', coalesce(sum(total_amount) filter (where payment_method = 'gcash'), 0),
           'maya',  coalesce(sum(total_amount) filter (where payment_method = 'maya'), 0))
    into ow from public.open_play_payments p
   where p.source = 'walk_in' and p.verified_at is not null
     and p.status in ('confirmed', 'refund_owed', 'refunded')
     and (public.service_slot(date_trunc('hour', p.created_at), s)).service_date = p_date;

  select jsonb_build_object(
           'gcash', coalesce(sum(total_amount) filter (where payment_method = 'gcash'), 0),
           'maya',  coalesce(sum(total_amount) filter (where payment_method = 'maya'), 0))
    into oc from public.bookings b
   where b.source = 'online' and b.status = 'confirmed' and b.verified_at is not null
     and (public.service_slot(date_trunc('hour', b.verified_at), s)).service_date = p_date;

  select jsonb_build_object(
           'gcash', coalesce(sum(total_amount) filter (where payment_method = 'gcash'), 0),
           'maya',  coalesce(sum(total_amount) filter (where payment_method = 'maya'), 0))
    into oo from public.open_play_payments p
   where p.source = 'online' and p.verified_at is not null
     and p.status in ('confirmed', 'refund_owed', 'refunded')
     and (public.service_slot(date_trunc('hour', p.verified_at), s)).service_date = p_date;

  select coalesce(sum(amount), 0)::int into v_out from public.store_cash_outs where service_date = p_date;

  return jsonb_build_object(
    'cash',  (st->>'cash')::int + (gr->>'cash')::int + (cw->>'cash')::int + (ow->>'cash')::int - v_out,
    'gcash', (st->>'gcash')::int + (gr->>'gcash')::int + (cw->>'gcash')::int + (ow->>'gcash')::int + (oc->>'gcash')::int + (oo->>'gcash')::int,
    'maya',  (st->>'maya')::int + (gr->>'maya')::int + (cw->>'maya')::int + (ow->>'maya')::int + (oc->>'maya')::int + (oo->>'maya')::int,
    'breakdown', jsonb_build_object('store', st, 'rentals', gr, 'court_walk_in', cw, 'open_play_walk_in', ow,
                                    'online_court', oc, 'online_open_play', oo, 'cash_outs', v_out));
end $$;

-- ---------------------------------------------------------------- reports

-- store items only: rentals are left out so they aren't counted twice
create or replace function public.store_report(p_from date, p_to date) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare s public.settings;
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  select * into s from public.settings;
  return jsonb_build_object(
    'daily', coalesce((select jsonb_agg(d order by d.date) from (
        select ss.service_date as date, ss.payment_method as method,
               sum(l.line_total)::int as revenue, round(sum(l.qty * l.unit_cost), 2) as cost
          from public.store_sales ss join public.store_sale_lines l on l.sale_id = ss.id
          join public.store_items i on i.id = l.item_id
         where i.kind <> 'rental' and ss.status = 'completed' and ss.service_date between p_from and p_to
         group by 1, 2) d), '[]'::jsonb),
    'items', coalesce((select jsonb_agg(x order by x.revenue desc) from (
        select i.id as item_id, i.name, i.kind, sum(l.qty)::int as units, sum(l.line_total)::int as revenue,
               round(sum(l.qty * l.unit_cost), 2) as cost
          from public.store_sales ss join public.store_sale_lines l on l.sale_id = ss.id
          join public.store_items i on i.id = l.item_id
         where i.kind <> 'rental' and ss.status = 'completed' and ss.service_date between p_from and p_to
         group by 1, 2, 3) x), '[]'::jsonb),
    'losses', coalesce((select jsonb_agg(x order by x.date) from (
        select (public.service_slot(date_trunc('hour', m.created_at), s)).service_date as date,
               i.name as item, -m.qty as qty, m.reason, round(-m.qty * coalesce(m.unit_cost, 0), 2) as cost
          from public.store_stock_moves m join public.store_items i on i.id = m.item_id
         where m.kind = 'correction' and m.qty < 0
           and (public.service_slot(date_trunc('hour', m.created_at), s)).service_date between p_from and p_to) x),
      '[]'::jsonb),
    'low_stock', coalesce((select jsonb_agg(x order by x.on_hand) from (
        select i.name, public.store_on_hand(i.id) as on_hand, i.low_stock_at
          from public.store_items i
         where i.kind = 'shelf' and i.active and i.low_stock_at is not null
           and public.store_on_hand(i.id) <= i.low_stock_at) x), '[]'::jsonb)
  );
end $$;

-- adds 'gear' (rentals by day, item and method); 'store' leaves rentals out
create or replace function public.report_summary(p_from date, p_to date)
returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare s public.settings; result jsonb;
begin
  if not public.is_admin() then raise exception 'forbidden'; end if;
  select * into s from public.settings;
  with hrs as (
    select bs.booking_id, bs.court_id, b.payment_method, b.source, b.rate_per_hour,
           ss.service_date, ss.sh
      from public.booking_slots bs
      join public.bookings b on b.id = bs.booking_id
      cross join lateral public.service_slot(bs.slot_start, s) ss
     where b.status = 'confirmed'
       and bs.slot_start >= ((p_from::timestamp + make_interval(hours => s.early_start)) at time zone 'Asia/Manila')
       and bs.slot_start <  (((p_to + 1)::timestamp + make_interval(hours => s.early_start)) at time zone 'Asia/Manila')
  ),
  op as (
    select ses.service_date, p.payment_method, p.source, p.player_count, p.total_amount
      from public.open_play_payments p
      join public.open_play_sessions ses on ses.id = p.session_id
     where p.verified_at is not null
       and p.status in ('confirmed', 'refund_owed', 'refunded')
       and ses.service_date between p_from and p_to
  ),
  refunds as (
    select (p.refunded_at at time zone 'Asia/Manila')::date as date, p.player_count, p.total_amount
      from public.open_play_payments p
     where p.status = 'refunded' and p.verified_at is not null
       and (p.refunded_at at time zone 'Asia/Manila')::date between p_from and p_to
  )
  select jsonb_build_object(
    'daily', coalesce((select jsonb_agg(d) from (
        select service_date as date, court_id as court, coalesce(payment_method, 'cash') as method, source,
               count(distinct booking_id) as bookings, count(*) as hours, sum(rate_per_hour) as revenue
          from hrs group by 1, 2, 3, 4 order by 1) d), '[]'::jsonb),
    'heat', coalesce((select jsonb_agg(h) from (
        select extract(isodow from service_date)::int as dow, sh, count(*) as hours
          from hrs group by 1, 2) h), '[]'::jsonb),
    'open_play', coalesce((select jsonb_agg(o) from (
        select service_date as date, coalesce(payment_method, 'cash') as method, source,
               count(*) as payments, sum(player_count) as players, sum(total_amount) as revenue
          from op group by 1, 2, 3 order by 1) o), '[]'::jsonb),
    'open_play_refunds', coalesce((select jsonb_agg(r) from (
        select date, count(*) as payments, sum(player_count) as players, sum(total_amount) as amount
          from refunds group by 1 order by 1) r), '[]'::jsonb),
    'open_play_sessions', coalesce((select jsonb_agg(x) from (
        select ses.id as session_id, ses.service_date as date, ses.starts_at, ses.ends_at,
               (select count(*) from public.open_play_session_courts c where c.session_id = ses.id) as courts,
               public.open_play_limit(ses.id) as max_players,
               coalesce((select sum(p.player_count) from public.open_play_payments p
                          where p.session_id = ses.id and p.verified_at is not null
                            and p.status in ('confirmed', 'refund_owed', 'refunded')), 0) as players,
               ses.status
          from public.open_play_sessions ses
         where ses.service_date between p_from and p_to
         order by ses.starts_at) x), '[]'::jsonb),
    'refunds_owed', (select count(*) from public.open_play_payments where status = 'refund_owed'),
    'store', coalesce((select jsonb_agg(x) from (
        select ss.service_date as date, ss.payment_method as method,
               sum(l.line_total)::int as revenue, round(sum(l.qty * l.unit_cost), 2) as cost
          from public.store_sales ss join public.store_sale_lines l on l.sale_id = ss.id
          join public.store_items i on i.id = l.item_id
         where i.kind <> 'rental' and ss.status = 'completed' and ss.service_date between p_from and p_to
         group by 1, 2 order by 1) x), '[]'::jsonb),
    'gear', coalesce((select jsonb_agg(x) from (
        select ss.service_date as date, i.name as item, ss.payment_method as method,
               sum(l.qty)::int as qty, sum(l.line_total)::int as revenue
          from public.store_sales ss join public.store_sale_lines l on l.sale_id = ss.id
          join public.store_items i on i.id = l.item_id
         where i.kind = 'rental' and ss.status = 'completed' and ss.service_date between p_from and p_to
         group by 1, 2, 3 order by 1) x), '[]'::jsonb)
  ) into result;
  return result;
end $$;

-- ---------------------------------------------------------------- no new Maya payments

-- One guard on every table that records how money moved. It fires only when a row is added or its
-- method changes, so past Maya payments can still be approved, refunded or reported.
create function public.reject_maya() returns trigger
language plpgsql set search_path = '' as $$
declare v_new text := to_jsonb(new) ->> tg_argv[0];
begin
  if v_new = 'maya' and (tg_op = 'INSERT' or (to_jsonb(old) ->> tg_argv[0]) is distinct from 'maya') then
    raise exception 'invalid_method';
  end if;
  return new;
end $$;
revoke execute on function public.reject_maya() from public, anon, authenticated;

create trigger bookings_no_maya before insert or update of payment_method on public.bookings
  for each row execute function public.reject_maya('payment_method');
create trigger open_play_payments_no_maya before insert or update of payment_method on public.open_play_payments
  for each row execute function public.reject_maya('payment_method');
create trigger store_sales_no_maya before insert or update of payment_method on public.store_sales
  for each row execute function public.reject_maya('payment_method');
create trigger store_stock_moves_no_maya before insert or update of paid_from on public.store_stock_moves
  for each row execute function public.reject_maya('paid_from');
