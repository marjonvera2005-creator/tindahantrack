
create table if not exists public.customers (
  id                     uuid primary key,
  owner_id               uuid not null default auth.uid()
                           references public.profiles (id) on delete cascade,
  name                   text not null check (char_length(btrim(name)) between 1 and 60),
  phone                  text check (phone is null or char_length(phone) between 1 and 20),
  note                   text check (note is null or char_length(note) <= 120),
  credit_limit_centavos  bigint check (credit_limit_centavos is null or credit_limit_centavos > 0),
  created_at             timestamptz not null,
  updated_at             timestamptz not null,
  deleted_at             timestamptz,
  version                integer not null default 1 check (version >= 1),
  server_updated_at      timestamptz not null default now(),
  unique (id, owner_id)
);

create table if not exists public.customer_payments (
  id                 uuid primary key,
  owner_id           uuid not null default auth.uid()
                       references public.profiles (id) on delete cascade,
  customer_id        uuid not null,
  amount_centavos    bigint not null check (amount_centavos between 1 and 99999999999),
  note               text check (note is null or char_length(note) <= 120),
  paid_at            timestamptz not null,
  voided_at          timestamptz,
  created_at         timestamptz not null,
  updated_at         timestamptz not null,
  version            integer not null default 1 check (version >= 1),
  server_updated_at  timestamptz not null default now(),
  -- A payment belongs to a customer of the same owner.
  foreign key (customer_id, owner_id)
    references public.customers (id, owner_id)
);

alter table public.sales
  add column if not exists payment_method text not null default 'cash'
    check (payment_method in ('cash','utang')),
  add column if not exists customer_id uuid;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'sales_customer_fk') then
    alter table public.sales
      add constraint sales_customer_fk
      foreign key (customer_id, owner_id)
      references public.customers (id, owner_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'sales_utang_has_customer') then
    alter table public.sales
      add constraint sales_utang_has_customer
      check ((payment_method = 'utang') = (customer_id is not null));
  end if;
end;
$$;

create index if not exists customers_pull on public.customers (owner_id, server_updated_at);
create index if not exists customer_payments_pull
  on public.customer_payments (owner_id, server_updated_at);
create index if not exists customer_payments_customer
  on public.customer_payments (customer_id);
create index if not exists sales_customer on public.sales (customer_id);

-- 2. Triggers -----------------------------------------------------------------

drop trigger if exists customers_server_updated_at on public.customers;
create trigger customers_server_updated_at before insert or update on public.customers
  for each row execute function public.tt_set_server_updated_at();
drop trigger if exists customer_payments_server_updated_at on public.customer_payments;
create trigger customer_payments_server_updated_at
  before insert or update on public.customer_payments
  for each row execute function public.tt_set_server_updated_at();
drop trigger if exists customers_keep_owner on public.customers;
create trigger customers_keep_owner before update on public.customers
  for each row execute function public.tt_keep_owner();
drop trigger if exists customer_payments_keep_owner on public.customer_payments;
create trigger customer_payments_keep_owner before update on public.customer_payments
  for each row execute function public.tt_keep_owner();

-- 3. Row level security: your own rows only, no delete ------------------------

alter table public.customers enable row level security;
alter table public.customer_payments enable row level security;

do $$
declare
  t text;
begin
  foreach t in array array['customers','customer_payments'] loop
    execute format('drop policy if exists %I on public.%I', t || '_select_own', t);
    execute format('drop policy if exists %I on public.%I', t || '_insert_own', t);
    execute format('drop policy if exists %I on public.%I', t || '_update_own', t);
    execute format(
      'create policy %I on public.%I for select to authenticated
         using (owner_id = (select auth.uid()))', t || '_select_own', t);
    execute format(
      'create policy %I on public.%I for insert to authenticated
         with check (owner_id = (select auth.uid()))', t || '_insert_own', t);
    execute format(
      'create policy %I on public.%I for update to authenticated
         using (owner_id = (select auth.uid()))
         with check (owner_id = (select auth.uid()))', t || '_update_own', t);
  end loop;
end;
$$;

revoke all on public.customers, public.customer_payments from anon, authenticated;
grant select, insert, update on public.customers, public.customer_payments
  to authenticated;

-- 4. Sync functions -----------------------------------------------------------

create or replace function public.push_customers(p_rows jsonb)
returns table (id uuid, result text, server_row jsonb)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r   jsonb;
  inc public.customers;
  cur public.customers;
  me  uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  for r in select value from jsonb_array_elements(p_rows) loop
    inc := jsonb_populate_record(null::public.customers, r);
    select * into cur from public.customers c where c.id = inc.id;
    if not found then
      insert into public.customers (id, owner_id, name, phone, note,
        credit_limit_centavos, created_at, updated_at, deleted_at, version)
      values (inc.id, me, inc.name, inc.phone, inc.note,
        inc.credit_limit_centavos, inc.created_at, inc.updated_at,
        inc.deleted_at, inc.version);
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version > cur.version then
      update public.customers c set
        name = inc.name,
        phone = inc.phone,
        note = inc.note,
        credit_limit_centavos = inc.credit_limit_centavos,
        updated_at = inc.updated_at,
        deleted_at = inc.deleted_at,
        version = inc.version
      where c.id = inc.id;
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version = cur.version and inc.updated_at = cur.updated_at then
      return query select inc.id, 'duplicate'::text, null::jsonb;
    else
      return query select inc.id, 'conflict'::text, to_jsonb(cur);
    end if;
  end loop;
end;
$$;

-- A payment's amount and customer never change; only "voided" can be set.
create or replace function public.push_customer_payments(p_rows jsonb)
returns table (id uuid, result text, server_row jsonb)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r   jsonb;
  inc public.customer_payments;
  cur public.customer_payments;
  me  uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  for r in select value from jsonb_array_elements(p_rows) loop
    inc := jsonb_populate_record(null::public.customer_payments, r);
    select * into cur from public.customer_payments p where p.id = inc.id;
    if not found then
      insert into public.customer_payments (id, owner_id, customer_id,
        amount_centavos, note, paid_at, voided_at, created_at, updated_at,
        version)
      values (inc.id, me, inc.customer_id, inc.amount_centavos, inc.note,
        inc.paid_at, inc.voided_at, inc.created_at, inc.updated_at,
        inc.version);
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version > cur.version then
      update public.customer_payments p set
        voided_at = coalesce(cur.voided_at, inc.voided_at),
        updated_at = inc.updated_at,
        version = inc.version
      where p.id = inc.id;
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version = cur.version and inc.updated_at = cur.updated_at then
      return query select inc.id, 'duplicate'::text, null::jsonb;
    else
      return query select inc.id, 'conflict'::text, to_jsonb(cur);
    end if;
  end loop;
end;
$$;

-- Same as 0001, plus payment_method and customer_id on new sales.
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
      source, payment_method, customer_id, status, reversed_at,
      reversal_reason, created_at, updated_at, version)
    values (inc.id, me, inc.transaction_no, inc.transaction_at,
      inc.total_centavos, inc.amount_received_centavos, inc.change_centavos,
      inc.item_count, inc.source, coalesce(inc.payment_method, 'cash'),
      inc.customer_id, inc.status, inc.reversed_at, inc.reversal_reason,
      inc.created_at, inc.updated_at, inc.version);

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

revoke execute on function
  public.push_customers(jsonb), public.push_customer_payments(jsonb)
  from public, anon;
grant execute on function
  public.push_customers(jsonb), public.push_customer_payments(jsonb),
  public.push_sale(jsonb, jsonb)
  to authenticated;

-- Quick check: should return two rows.
select table_name from information_schema.tables
where table_schema = 'public'
  and table_name in ('customers', 'customer_payments');
