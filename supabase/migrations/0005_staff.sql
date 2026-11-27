
-- 1. Tables -------------------------------------------------------------------

create table if not exists public.staff (
  id                 uuid primary key,
  owner_id           uuid not null default auth.uid()
                       references public.profiles (id) on delete cascade,
  name               text not null check (char_length(btrim(name)) between 1 and 40),
  -- Salted slow hash of the staff PIN, never the PIN itself.
  pin_hash           text not null check (char_length(pin_hash) between 20 and 200),
  created_at         timestamptz not null,
  updated_at         timestamptz not null,
  deleted_at         timestamptz,
  version            integer not null default 1 check (version >= 1),
  server_updated_at  timestamptz not null default now(),
  unique (id, owner_id)
);

alter table public.sales add column if not exists staff_id uuid;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'sales_staff_fk') then
    alter table public.sales
      add constraint sales_staff_fk
      foreign key (staff_id, owner_id)
      references public.staff (id, owner_id);
  end if;
end;
$$;

create index if not exists staff_pull on public.staff (owner_id, server_updated_at);
create index if not exists sales_staff on public.sales (staff_id);

-- 2. Triggers -----------------------------------------------------------------

drop trigger if exists staff_server_updated_at on public.staff;
create trigger staff_server_updated_at before insert or update on public.staff
  for each row execute function public.tt_set_server_updated_at();
drop trigger if exists staff_keep_owner on public.staff;
create trigger staff_keep_owner before update on public.staff
  for each row execute function public.tt_keep_owner();

-- 3. Row level security: your own rows only, no delete ------------------------

alter table public.staff enable row level security;

drop policy if exists staff_select_own on public.staff;
drop policy if exists staff_insert_own on public.staff;
drop policy if exists staff_update_own on public.staff;
create policy staff_select_own on public.staff for select to authenticated
  using (owner_id = (select auth.uid()));
create policy staff_insert_own on public.staff for insert to authenticated
  with check (owner_id = (select auth.uid()));
create policy staff_update_own on public.staff for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

revoke all on public.staff from anon, authenticated;
grant select, insert, update on public.staff to authenticated;

-- 4. Sync functions -----------------------------------------------------------

-- A staff member's PIN never changes (remove and add again); only the name
-- and "removed" can.
create or replace function public.push_staff(p_rows jsonb)
returns table (id uuid, result text, server_row jsonb)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r   jsonb;
  inc public.staff;
  cur public.staff;
  me  uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  for r in select value from jsonb_array_elements(p_rows) loop
    inc := jsonb_populate_record(null::public.staff, r);
    select * into cur from public.staff s where s.id = inc.id;
    if not found then
      insert into public.staff (id, owner_id, name, pin_hash, created_at,
        updated_at, deleted_at, version)
      values (inc.id, me, inc.name, inc.pin_hash, inc.created_at,
        inc.updated_at, inc.deleted_at, inc.version);
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version > cur.version then
      update public.staff s set
        name = inc.name,
        updated_at = inc.updated_at,
        -- Once removed, always removed.
        deleted_at = coalesce(cur.deleted_at, inc.deleted_at),
        version = inc.version
      where s.id = inc.id;
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version = cur.version and inc.updated_at = cur.updated_at then
      return query select inc.id, 'duplicate'::text, null::jsonb;
    else
      return query select inc.id, 'conflict'::text, to_jsonb(cur);
    end if;
  end loop;
end;
$$;

-- Same as 0004, plus staff_id (who recorded the sale) on new sales.
create or replace function public.push_sale(p_sale jsonb, p_items jsonb)
returns table (result text, server_row jsonb)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  inc       public.sales;
  cur       public.sales;
  me        uuid := auth.uid();
  n_items   integer;
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  inc := jsonb_populate_record(null::public.sales, p_sale);
  select * into cur from public.sales s where s.id = inc.id;

  if not found then
    insert into public.sales (id, owner_id, transaction_no, transaction_at,
      total_centavos, amount_received_centavos, change_centavos, item_count,
      source, payment_method, customer_id, staff_id, status, reversed_at,
      reversal_reason, created_at, updated_at, version)
    values (inc.id, me, inc.transaction_no, inc.transaction_at,
      inc.total_centavos, inc.amount_received_centavos, inc.change_centavos,
      inc.item_count, inc.source, coalesce(inc.payment_method, 'cash'),
      inc.customer_id, inc.staff_id, inc.status, inc.reversed_at,
      inc.reversal_reason, inc.created_at, inc.updated_at, inc.version);

    insert into public.sale_items (id, sale_id, owner_id, product_id,
      product_name_snapshot, unit_snapshot, quantity_milli,
      unit_price_centavos, unit_cost_centavos, subtotal_centavos, created_at)
    select x.id, inc.id, me, x.product_id, x.product_name_snapshot,
      x.unit_snapshot, x.quantity_milli, x.unit_price_centavos,
      x.unit_cost_centavos, x.subtotal_centavos, x.created_at
    from jsonb_populate_recordset(null::public.sale_items, p_items) x;

    get diagnostics n_items = row_count;
    if n_items <> inc.item_count then
      raise exception 'Sale % has % items but item_count is %',
        inc.id, n_items, inc.item_count;
    end if;
    if (select coalesce(sum(i.subtotal_centavos), -1)
          from public.sale_items i where i.sale_id = inc.id) <> inc.total_centavos then
      raise exception 'Sale % total does not match its items', inc.id;
    end if;
    return query select 'applied'::text, null::jsonb;

  elsif inc.version > cur.version then
    update public.sales s set
      status = inc.status,
      reversed_at = inc.reversed_at,
      reversal_reason = inc.reversal_reason,
      updated_at = inc.updated_at,
      version = inc.version
    where s.id = inc.id;
    return query select 'applied'::text, null::jsonb;

  elsif inc.version = cur.version and inc.updated_at = cur.updated_at then
    return query select 'duplicate'::text, null::jsonb;

  else
    return query select 'conflict'::text, to_jsonb(cur);
  end if;
end;
$$;

revoke execute on function public.push_staff(jsonb) from public, anon;
grant execute on function public.push_staff(jsonb), public.push_sale(jsonb, jsonb)
  to authenticated;

-- Quick check: should return one row.
select table_name from information_schema.tables
where table_schema = 'public' and table_name = 'staff';
