create or replace function public.tt_set_server_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.server_updated_at := now();
  return new;
end;
$$;

-- owner_id is fixed once a row exists.
create or replace function public.tt_keep_owner()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.owner_id is distinct from old.owner_id then
    raise exception 'owner_id cannot be changed';
  end if;
  return new;
end;
$$;


-- -----------------------------------------------------------------------------
-- 2. Tables
-- -----------------------------------------------------------------------------

create table public.profiles (
  id                 uuid primary key references auth.users (id) on delete cascade,
  email              text not null default '',
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  server_updated_at  timestamptz not null default now()
);

create table public.settings (
  owner_id             uuid primary key default auth.uid()
                         references public.profiles (id) on delete cascade,
  store_name           text not null check (char_length(btrim(store_name)) between 1 and 60),
  currency_code        text not null default 'PHP' check (currency_code = 'PHP'),
  notify_low_stock     boolean not null default true,
  notify_out_of_stock  boolean not null default true,
  created_at           timestamptz not null,
  updated_at           timestamptz not null,
  version              integer not null default 1 check (version >= 1),
  server_updated_at    timestamptz not null default now()
);

create table public.categories (
  id                 uuid primary key,
  owner_id           uuid not null default auth.uid()
                       references public.profiles (id) on delete cascade,
  name               text not null check (char_length(btrim(name)) between 1 and 40),
  created_at         timestamptz not null,
  updated_at         timestamptz not null,
  deleted_at         timestamptz,
  version            integer not null default 1 check (version >= 1),
  server_updated_at  timestamptz not null default now(),
  unique (id, owner_id)
);

create table public.products (
  id                       uuid primary key,
  owner_id                 uuid not null default auth.uid()
                             references public.profiles (id) on delete cascade,
  category_id              uuid,
  name                     text not null check (char_length(btrim(name)) between 1 and 80),
  unit                     text not null
                             check (unit in ('pc','pack','bottle','box','sachet','kg','g')),
  purchase_price_centavos  bigint not null default 0
                             check (purchase_price_centavos between 0 and 99999999),
  selling_price_centavos   bigint not null
                             check (selling_price_centavos between 1 and 99999999),
  stock_qty_milli          bigint not null default 0
                             check (stock_qty_milli between 0 and 999999999),
  min_stock_milli          bigint not null default 0
                             check (min_stock_milli between 0 and 999999999),
  image_path               text,
  status                   text not null default 'active'
                             check (status in ('active','archived')),
  created_at               timestamptz not null,
  updated_at               timestamptz not null,
  deleted_at               timestamptz,
  version                  integer not null default 1 check (version >= 1),
  server_updated_at        timestamptz not null default now(),
  unique (id, owner_id),
  -- Whole-number units cannot hold fractions.
  check (unit in ('kg','g')
         or (stock_qty_milli % 1000 = 0 and min_stock_milli % 1000 = 0)),
  foreign key (category_id, owner_id)
    references public.categories (id, owner_id)
);

create table public.sales (
  id                        uuid primary key,
  owner_id                  uuid not null default auth.uid()
                              references public.profiles (id) on delete cascade,
  transaction_no            text not null,
  transaction_at            timestamptz not null,
  total_centavos            bigint not null check (total_centavos >= 0),
  amount_received_centavos  bigint,
  change_centavos           bigint,
  item_count                integer not null check (item_count > 0),
  source                    text not null default 'sale_form'
                              check (source in ('sale_form','reduce_stock')),
  status                    text not null default 'completed'
                              check (status in ('completed','reversed')),
  reversed_at               timestamptz,
  reversal_reason           text,
  created_at                timestamptz not null,
  updated_at                timestamptz not null,
  version                   integer not null default 1 check (version >= 1),
  server_updated_at         timestamptz not null default now(),
  unique (id, owner_id),
  unique (owner_id, transaction_no),
  -- Cash received and change are both empty, or both set and consistent.
  check (
    (amount_received_centavos is null and change_centavos is null)
    or (amount_received_centavos >= total_centavos
        and change_centavos = amount_received_centavos - total_centavos)
  ),
  check ((status = 'reversed') = (reversed_at is not null))
);

create table public.sale_items (
  id                     uuid primary key,
  sale_id                uuid not null,
  owner_id               uuid not null default auth.uid()
                           references public.profiles (id) on delete cascade,
  product_id             uuid not null,
  product_name_snapshot  text not null,
  unit_snapshot          text not null
                           check (unit_snapshot in ('pc','pack','bottle','box','sachet','kg','g')),
  quantity_milli         bigint not null check (quantity_milli between 1 and 999999999),
  unit_price_centavos    bigint not null check (unit_price_centavos between 0 and 99999999),
  unit_cost_centavos     bigint not null check (unit_cost_centavos between 0 and 99999999),
  subtotal_centavos      bigint not null,
  created_at             timestamptz not null,
  server_updated_at      timestamptz not null default now(),
  unique (sale_id, product_id),
  -- Same rounding as the app: price x qty / 1000, half up.
  check (subtotal_centavos = (unit_price_centavos * quantity_milli + 500) / 1000),
  foreign key (sale_id, owner_id) references public.sales (id, owner_id),
  foreign key (product_id, owner_id) references public.products (id, owner_id)
);

create table public.stock_movements (
  id                     uuid primary key,
  owner_id               uuid not null default auth.uid()
                           references public.profiles (id) on delete cascade,
  product_id             uuid not null,
  movement_type          text not null
                           check (movement_type in ('SALE','RESTOCK','ADJUSTMENT','SALE_REVERSAL')),
  quantity_change_milli  bigint not null check (quantity_change_milli <> 0),
  previous_qty_milli     bigint not null check (previous_qty_milli >= 0),
  new_qty_milli          bigint not null check (new_qty_milli >= 0),
  unit_cost_centavos     bigint check (unit_cost_centavos is null or unit_cost_centavos >= 0),
  reason                 text check (reason is null or char_length(reason) <= 120),
  sale_id                uuid,
  created_at             timestamptz not null,
  server_updated_at      timestamptz not null default now(),
  check (new_qty_milli = previous_qty_milli + quantity_change_milli),
  check (
    (movement_type in ('RESTOCK','SALE_REVERSAL') and quantity_change_milli > 0)
    or (movement_type = 'SALE' and quantity_change_milli < 0)
    or (movement_type = 'ADJUSTMENT')
  ),
  check ((movement_type in ('SALE','SALE_REVERSAL')) = (sale_id is not null)),
  foreign key (product_id, owner_id) references public.products (id, owner_id),
  foreign key (sale_id, owner_id) references public.sales (id, owner_id)
);

create table public.notifications (
  id                 uuid primary key,
  owner_id           uuid not null default auth.uid()
                       references public.profiles (id) on delete cascade,
  product_id         uuid not null,
  notification_type  text not null check (notification_type in ('LOW_STOCK','OUT_OF_STOCK')),
  message            text not null,
  stock_qty_milli    bigint not null check (stock_qty_milli >= 0),
  is_read            boolean not null default false,
  created_at         timestamptz not null,
  updated_at         timestamptz not null,
  version            integer not null default 1 check (version >= 1),
  server_updated_at  timestamptz not null default now(),
  foreign key (product_id, owner_id) references public.products (id, owner_id)
);


-- -----------------------------------------------------------------------------
-- 3. Indexes (pull-by-time per owner + foreign key lookups)
-- -----------------------------------------------------------------------------

create unique index categories_owner_name_active
  on public.categories (owner_id, lower(name)) where deleted_at is null;

create index categories_pull       on public.categories (owner_id, server_updated_at);
create index products_pull         on public.products (owner_id, server_updated_at);
create index products_category     on public.products (category_id, owner_id);
create index sales_pull            on public.sales (owner_id, server_updated_at);
create index sales_time            on public.sales (owner_id, transaction_at);
create index sale_items_pull       on public.sale_items (owner_id, server_updated_at);
create index sale_items_product    on public.sale_items (product_id, owner_id);
create index movements_pull        on public.stock_movements (owner_id, server_updated_at);
create index movements_product     on public.stock_movements (product_id, owner_id, created_at);
create index movements_sale        on public.stock_movements (sale_id, owner_id);
create index notifications_pull    on public.notifications (owner_id, server_updated_at);
create index notifications_product on public.notifications (product_id, owner_id);
create index settings_pull         on public.settings (server_updated_at);


-- -----------------------------------------------------------------------------
-- 4. Triggers
-- -----------------------------------------------------------------------------

do $$
declare
  t text;
begin
  foreach t in array array[
    'profiles','settings','categories','products','sales',
    'sale_items','stock_movements','notifications'
  ] loop
    execute format(
      'create trigger %I before insert or update on public.%I
         for each row execute function public.tt_set_server_updated_at()',
      t || '_server_updated_at', t);
  end loop;

  foreach t in array array[
    'settings','categories','products','sales','notifications'
  ] loop
    execute format(
      'create trigger %I before update on public.%I
         for each row execute function public.tt_keep_owner()',
      t || '_keep_owner', t);
  end loop;
end;
$$;

-- A sale can only go from completed to reversed. Everything else is fixed.
create or replace function public.tt_guard_sale_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.status = 'reversed' and new.status <> 'reversed' then
    raise exception 'A reversed sale cannot be restored';
  end if;
  if (new.id, new.transaction_no, new.transaction_at, new.total_centavos,
      new.amount_received_centavos, new.change_centavos, new.item_count,
      new.source, new.created_at)
     is distinct from
     (old.id, old.transaction_no, old.transaction_at, old.total_centavos,
      old.amount_received_centavos, old.change_centavos, old.item_count,
      old.source, old.created_at) then
    raise exception 'Only the status of a sale can change after it is saved';
  end if;
  return new;
end;
$$;

create trigger sales_guard_update
  before update on public.sales
  for each row execute function public.tt_guard_sale_update();

-- Create a profile row automatically when someone signs up.
create or replace function public.tt_handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email)
  values (new.id, coalesce(new.email, ''))
  on conflict (id) do nothing;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.tt_handle_new_user();


-- -----------------------------------------------------------------------------
-- 5. Row Level Security
-- -----------------------------------------------------------------------------

alter table public.profiles        enable row level security;
alter table public.settings        enable row level security;
alter table public.categories      enable row level security;
alter table public.products        enable row level security;
alter table public.sales           enable row level security;
alter table public.sale_items      enable row level security;
alter table public.stock_movements enable row level security;
alter table public.notifications   enable row level security;

-- profiles: read and update your own; rows are created by the trigger above.
create policy profiles_select_own on public.profiles
  for select to authenticated using (id = (select auth.uid()));
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- Editable tables: select, insert, update your own. No delete policy.
do $$
declare
  t text;
begin
  foreach t in array array['settings','categories','products','sales','notifications'] loop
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

  -- Ledger tables: select and insert only. Rows can never be edited.
  foreach t in array array['sale_items','stock_movements'] loop
    execute format(
      'create policy %I on public.%I for select to authenticated
         using (owner_id = (select auth.uid()))', t || '_select_own', t);
    execute format(
      'create policy %I on public.%I for insert to authenticated
         with check (owner_id = (select auth.uid()))', t || '_insert_own', t);
  end loop;
end;
$$;

-- Table privileges. Nothing for anonymous visitors; no DELETE for anyone in the app.
revoke all on public.profiles, public.settings, public.categories, public.products,
              public.sales, public.sale_items, public.stock_movements,
              public.notifications
  from anon, authenticated;

grant select, update                 on public.profiles to authenticated;
grant select, insert, update         on public.settings, public.categories,
                                        public.products, public.sales,
                                        public.notifications to authenticated;
grant select, insert                 on public.sale_items, public.stock_movements
                                        to authenticated;


-- -----------------------------------------------------------------------------
-- 6. Sync functions (called by the app; RLS still applies: security invoker)
--
-- Results per row:
--   applied   = saved on the server
--   duplicate = the server already has this exact version (safe re-upload)
--   conflict  = the server has a different or newer version; server_row
--               is returned so the app can show both to the owner
-- -----------------------------------------------------------------------------

create or replace function public.push_settings(p_rows jsonb)
returns table (owner_id uuid, result text, server_row jsonb)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r   jsonb;
  inc public.settings;
  cur public.settings;
  me  uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  for r in select value from jsonb_array_elements(p_rows) loop
    inc := jsonb_populate_record(null::public.settings, r);
    select * into cur from public.settings s where s.owner_id = me;
    if not found then
      insert into public.settings (owner_id, store_name, currency_code,
        notify_low_stock, notify_out_of_stock, created_at, updated_at, version)
      values (me, inc.store_name, coalesce(inc.currency_code, 'PHP'),
        inc.notify_low_stock, inc.notify_out_of_stock,
        inc.created_at, inc.updated_at, inc.version);
      return query select me, 'applied'::text, null::jsonb;
    elsif inc.version > cur.version then
      update public.settings s set
        store_name = inc.store_name,
        notify_low_stock = inc.notify_low_stock,
        notify_out_of_stock = inc.notify_out_of_stock,
        updated_at = inc.updated_at,
        version = inc.version
      where s.owner_id = me;
      return query select me, 'applied'::text, null::jsonb;
    elsif inc.version = cur.version and inc.updated_at = cur.updated_at then
      return query select me, 'duplicate'::text, null::jsonb;
    else
      return query select me, 'conflict'::text, to_jsonb(cur);
    end if;
  end loop;
end;
$$;

create or replace function public.push_categories(p_rows jsonb)
returns table (id uuid, result text, server_row jsonb)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r   jsonb;
  inc public.categories;
  cur public.categories;
  me  uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  for r in select value from jsonb_array_elements(p_rows) loop
    inc := jsonb_populate_record(null::public.categories, r);
    select * into cur from public.categories c where c.id = inc.id;
    if not found then
      insert into public.categories (id, owner_id, name, created_at,
        updated_at, deleted_at, version)
      values (inc.id, me, inc.name, inc.created_at,
        inc.updated_at, inc.deleted_at, inc.version);
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version > cur.version then
      update public.categories c set
        name = inc.name,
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

create or replace function public.push_products(p_rows jsonb)
returns table (id uuid, result text, server_row jsonb)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r   jsonb;
  inc public.products;
  cur public.products;
  me  uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  for r in select value from jsonb_array_elements(p_rows) loop
    inc := jsonb_populate_record(null::public.products, r);
    select * into cur from public.products p where p.id = inc.id;
    if not found then
      insert into public.products (id, owner_id, category_id, name, unit,
        purchase_price_centavos, selling_price_centavos, stock_qty_milli,
        min_stock_milli, image_path, status, created_at, updated_at,
        deleted_at, version)
      values (inc.id, me, inc.category_id, inc.name, inc.unit,
        inc.purchase_price_centavos, inc.selling_price_centavos,
        inc.stock_qty_milli, inc.min_stock_milli, inc.image_path, inc.status,
        inc.created_at, inc.updated_at, inc.deleted_at, inc.version);
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version > cur.version then
      update public.products p set
        category_id = inc.category_id,
        name = inc.name,
        unit = inc.unit,
        purchase_price_centavos = inc.purchase_price_centavos,
        selling_price_centavos = inc.selling_price_centavos,
        stock_qty_milli = inc.stock_qty_milli,
        min_stock_milli = inc.min_stock_milli,
        image_path = inc.image_path,
        status = inc.status,
        updated_at = inc.updated_at,
        deleted_at = inc.deleted_at,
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

-- Saves a sale and all its items in ONE server transaction (all or nothing).
-- An existing sale only accepts a newer version (completed -> reversed).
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
      source, status, reversed_at, reversal_reason, created_at, updated_at,
      version)
    values (inc.id, me, inc.transaction_no, inc.transaction_at,
      inc.total_centavos, inc.amount_received_centavos, inc.change_centavos,
      inc.item_count, inc.source, inc.status, inc.reversed_at,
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

-- Stock movements are append-only, so re-uploading is always safe.
create or replace function public.push_movements(p_rows jsonb)
returns table (id uuid, result text)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r   jsonb;
  inc public.stock_movements;
  me  uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  for r in select value from jsonb_array_elements(p_rows) loop
    inc := jsonb_populate_record(null::public.stock_movements, r);
    insert into public.stock_movements (id, owner_id, product_id,
      movement_type, quantity_change_milli, previous_qty_milli, new_qty_milli,
      unit_cost_centavos, reason, sale_id, created_at)
    values (inc.id, me, inc.product_id, inc.movement_type,
      inc.quantity_change_milli, inc.previous_qty_milli, inc.new_qty_milli,
      inc.unit_cost_centavos, inc.reason, inc.sale_id, inc.created_at)
    on conflict on constraint stock_movements_pkey do nothing;
    if found then
      return query select inc.id, 'applied'::text;
    else
      return query select inc.id, 'duplicate'::text;
    end if;
  end loop;
end;
$$;

create or replace function public.push_notifications(p_rows jsonb)
returns table (id uuid, result text, server_row jsonb)
language plpgsql
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  r   jsonb;
  inc public.notifications;
  cur public.notifications;
  me  uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;
  for r in select value from jsonb_array_elements(p_rows) loop
    inc := jsonb_populate_record(null::public.notifications, r);
    select * into cur from public.notifications n where n.id = inc.id;
    if not found then
      insert into public.notifications (id, owner_id, product_id,
        notification_type, message, stock_qty_milli, is_read, created_at,
        updated_at, version)
      values (inc.id, me, inc.product_id, inc.notification_type, inc.message,
        inc.stock_qty_milli, inc.is_read, inc.created_at, inc.updated_at,
        inc.version);
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version > cur.version then
      update public.notifications n set
        is_read = inc.is_read,
        updated_at = inc.updated_at,
        version = inc.version
      where n.id = inc.id;
      return query select inc.id, 'applied'::text, null::jsonb;
    elsif inc.version = cur.version and inc.updated_at = cur.updated_at then
      return query select inc.id, 'duplicate'::text, null::jsonb;
    else
      return query select inc.id, 'conflict'::text, to_jsonb(cur);
    end if;
  end loop;
end;
$$;

-- Only signed-in users may call the sync functions.
revoke execute on function
  public.push_settings(jsonb), public.push_categories(jsonb),
  public.push_products(jsonb), public.push_sale(jsonb, jsonb),
  public.push_movements(jsonb), public.push_notifications(jsonb)
  from public, anon;
grant execute on function
  public.push_settings(jsonb), public.push_categories(jsonb),
  public.push_products(jsonb), public.push_sale(jsonb, jsonb),
  public.push_movements(jsonb), public.push_notifications(jsonb)
  to authenticated;

-- Internal trigger functions are not callable through the API.
revoke execute on function
  public.tt_set_server_updated_at(), public.tt_keep_owner(),
  public.tt_guard_sale_update(), public.tt_handle_new_user()
  from public, anon, authenticated;
