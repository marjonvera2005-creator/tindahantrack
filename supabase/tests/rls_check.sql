-- =============================================================================
-- TindahanTrack: security and sync check (Phase 3)
--
-- Run AFTER 0001_init.sql, in Supabase Dashboard > SQL Editor.
-- Everything happens inside one transaction that is rolled back at the end,
-- so the two test users and their rows are never saved.
--
-- Success: the last result shows  ALL CHECKS PASSED
-- Failure: the editor shows an error starting with  FAIL:
-- =============================================================================

begin;

-- Two throwaway owners (A and B).
insert into auth.users (instance_id, id, aud, role, email)
values
  ('00000000-0000-0000-0000-000000000000', '11111111-1111-4111-8111-111111111111',
   'authenticated', 'authenticated', 'rls-test-a@example.invalid'),
  ('00000000-0000-0000-0000-000000000000', '22222222-2222-4222-8222-222222222222',
   'authenticated', 'authenticated', 'rls-test-b@example.invalid');

do $$
begin
  if (select count(*) from public.profiles
      where id in ('11111111-1111-4111-8111-111111111111',
                   '22222222-2222-4222-8222-222222222222')) <> 2 then
    raise exception 'FAIL: sign-up trigger did not create profiles';
  end if;
end;
$$;

-- From here on, act as a normal app user (not the database admin).
set local role authenticated;

-- ---------------------------------------------------------------------------
-- Owner A creates data through the sync functions.
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims',
  '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);

do $$
declare
  res text;
  n   integer;
  ts  constant text := '2026-11-25T08:00:00Z';
begin
  -- settings
  select result into res from public.push_settings(jsonb_build_array(jsonb_build_object(
    'store_name', 'Tindahan ni Aling Nena', 'notify_low_stock', true,
    'notify_out_of_stock', true, 'created_at', ts, 'updated_at', ts, 'version', 1)));
  if res <> 'applied' then raise exception 'FAIL: settings push returned %', res; end if;

  -- category: first push applies, same push again is a duplicate
  select result into res from public.push_categories(jsonb_build_array(jsonb_build_object(
    'id', '33333333-3333-4333-8333-333333333333', 'name', 'Drinks',
    'created_at', ts, 'updated_at', ts, 'version', 1)));
  if res <> 'applied' then raise exception 'FAIL: category push returned %', res; end if;
  select result into res from public.push_categories(jsonb_build_array(jsonb_build_object(
    'id', '33333333-3333-4333-8333-333333333333', 'name', 'Drinks',
    'created_at', ts, 'updated_at', ts, 'version', 1)));
  if res <> 'duplicate' then raise exception 'FAIL: repeated category push returned %', res; end if;

  -- product
  select result into res from public.push_products(jsonb_build_array(jsonb_build_object(
    'id', '44444444-4444-4444-8444-444444444444',
    'category_id', '33333333-3333-4333-8333-333333333333',
    'name', 'Coke Mismo 290ml', 'unit', 'bottle',
    'purchase_price_centavos', 1500, 'selling_price_centavos', 2000,
    'stock_qty_milli', 7000, 'min_stock_milli', 2000, 'status', 'active',
    'created_at', ts, 'updated_at', ts, 'version', 1)));
  if res <> 'applied' then raise exception 'FAIL: product push returned %', res; end if;

  -- same version, different edit time = conflict
  select result into res from public.push_products(jsonb_build_array(jsonb_build_object(
    'id', '44444444-4444-4444-8444-444444444444',
    'category_id', '33333333-3333-4333-8333-333333333333',
    'name', 'Coke Mismo (other phone)', 'unit', 'bottle',
    'purchase_price_centavos', 1500, 'selling_price_centavos', 2000,
    'stock_qty_milli', 7000, 'min_stock_milli', 2000, 'status', 'active',
    'created_at', ts, 'updated_at', '2026-11-25T09:00:00Z', 'version', 1)));
  if res <> 'conflict' then raise exception 'FAIL: conflicting product push returned %', res; end if;

  -- a fractional quantity on a whole-number unit is rejected
  begin
    perform public.push_products(jsonb_build_array(jsonb_build_object(
      'id', '44444444-4444-4444-8444-000000000099', 'name', 'Bad', 'unit', 'pc',
      'selling_price_centavos', 100, 'stock_qty_milli', 1500,
      'created_at', ts, 'updated_at', ts, 'version', 1)));
    raise exception 'FAIL: 1.5 pcs was accepted';
  exception when check_violation then null;
  end;

  -- sale with one item (3 x 20.00 = 60.00), pushed twice
  select result into res from public.push_sale(
    jsonb_build_object(
      'id', '55555555-5555-4555-8555-555555555555', 'transaction_no', '261125-001',
      'transaction_at', ts, 'total_centavos', 6000,
      'amount_received_centavos', 10000, 'change_centavos', 4000,
      'item_count', 1, 'source', 'sale_form', 'status', 'completed',
      'created_at', ts, 'updated_at', ts, 'version', 1),
    jsonb_build_array(jsonb_build_object(
      'id', '66666666-6666-4666-8666-666666666666',
      'product_id', '44444444-4444-4444-8444-444444444444',
      'product_name_snapshot', 'Coke Mismo 290ml', 'unit_snapshot', 'bottle',
      'quantity_milli', 3000, 'unit_price_centavos', 2000,
      'unit_cost_centavos', 1500, 'subtotal_centavos', 6000, 'created_at', ts)));
  if res <> 'applied' then raise exception 'FAIL: sale push returned %', res; end if;

  select result into res from public.push_sale(
    jsonb_build_object(
      'id', '55555555-5555-4555-8555-555555555555', 'transaction_no', '261125-001',
      'transaction_at', ts, 'total_centavos', 6000,
      'amount_received_centavos', 10000, 'change_centavos', 4000,
      'item_count', 1, 'source', 'sale_form', 'status', 'completed',
      'created_at', ts, 'updated_at', ts, 'version', 1),
    '[]'::jsonb);
  if res <> 'duplicate' then raise exception 'FAIL: repeated sale push returned %', res; end if;
  select count(*) into n from public.sales;
  if n <> 1 then raise exception 'FAIL: expected 1 sale after re-upload, found %', n; end if;

  -- stock movement: applied once, duplicate after
  select result into res from public.push_movements(jsonb_build_array(jsonb_build_object(
    'id', '77777777-7777-4777-8777-777777777777',
    'product_id', '44444444-4444-4444-8444-444444444444',
    'movement_type', 'SALE', 'quantity_change_milli', -3000,
    'previous_qty_milli', 10000, 'new_qty_milli', 7000,
    'sale_id', '55555555-5555-4555-8555-555555555555', 'created_at', ts)));
  if res <> 'applied' then raise exception 'FAIL: movement push returned %', res; end if;
  select result into res from public.push_movements(jsonb_build_array(jsonb_build_object(
    'id', '77777777-7777-4777-8777-777777777777',
    'product_id', '44444444-4444-4444-8444-444444444444',
    'movement_type', 'SALE', 'quantity_change_milli', -3000,
    'previous_qty_milli', 10000, 'new_qty_milli', 7000,
    'sale_id', '55555555-5555-4555-8555-555555555555', 'created_at', ts)));
  if res <> 'duplicate' then raise exception 'FAIL: repeated movement push returned %', res; end if;

  -- reversing the sale (version 2) is allowed
  select result into res from public.push_sale(
    jsonb_build_object(
      'id', '55555555-5555-4555-8555-555555555555', 'transaction_no', '261125-001',
      'transaction_at', ts, 'total_centavos', 6000,
      'amount_received_centavos', 10000, 'change_centavos', 4000,
      'item_count', 1, 'source', 'sale_form', 'status', 'reversed',
      'reversed_at', '2026-11-25T10:00:00Z', 'reversal_reason', 'Wrong entry',
      'created_at', ts, 'updated_at', '2026-11-25T10:00:00Z', 'version', 2),
    '[]'::jsonb);
  if res <> 'applied' then raise exception 'FAIL: sale reversal returned %', res; end if;

  -- changing a saved sale's total is blocked
  begin
    update public.sales set total_centavos = 1 where id = '55555555-5555-4555-8555-555555555555';
    raise exception 'FAIL: a saved sale total was changed';
  exception when raise_exception then
    if sqlerrm like 'FAIL:%' then raise; end if;
  end;

  -- ledger rows cannot be edited, nothing can be deleted
  begin
    update public.stock_movements set reason = 'x';
    raise exception 'FAIL: a stock movement was edited';
  exception when insufficient_privilege then null;
  end;
  begin
    delete from public.products;
    raise exception 'FAIL: a product was deleted';
  exception when insufficient_privilege then null;
  end;
end;
$$;

-- ---------------------------------------------------------------------------
-- Owner B must not see or touch anything of A's.
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims',
  '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}', true);

do $$
declare
  n  integer;
  ts constant text := '2026-11-25T08:00:00Z';
begin
  if (select count(*) from public.settings) <> 0 then raise exception 'FAIL: B can see A settings'; end if;
  if (select count(*) from public.categories) <> 0 then raise exception 'FAIL: B can see A categories'; end if;
  if (select count(*) from public.products) <> 0 then raise exception 'FAIL: B can see A products'; end if;
  if (select count(*) from public.sales) <> 0 then raise exception 'FAIL: B can see A sales'; end if;
  if (select count(*) from public.sale_items) <> 0 then raise exception 'FAIL: B can see A sale items'; end if;
  if (select count(*) from public.stock_movements) <> 0 then raise exception 'FAIL: B can see A movements'; end if;
  if (select count(*) from public.profiles) <> 1 then raise exception 'FAIL: B sees other profiles'; end if;

  update public.products set name = 'changed by B';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAIL: B updated % of A''s products', n; end if;

  -- B cannot point a product at A's category
  begin
    insert into public.products (id, category_id, name, unit, selling_price_centavos,
      created_at, updated_at)
    values ('88888888-8888-4888-8888-888888888888',
      '33333333-3333-4333-8333-333333333333', 'Sneaky', 'pc', 100, ts::timestamptz, ts::timestamptz);
    raise exception 'FAIL: B linked a product to A''s category';
  exception when foreign_key_violation then null;
  end;

  -- B cannot overwrite A's product by pushing its id
  begin
    perform public.push_products(jsonb_build_array(jsonb_build_object(
      'id', '44444444-4444-4444-8444-444444444444', 'name', 'Taken over', 'unit', 'pc',
      'selling_price_centavos', 100, 'created_at', ts, 'updated_at', ts, 'version', 99)));
    raise exception 'FAIL: B pushed over A''s product';
  exception when unique_violation then null;
  end;

  -- B cannot insert a row claiming to be A
  begin
    insert into public.categories (id, owner_id, name, created_at, updated_at)
    values ('99999999-9999-4999-8999-999999999999',
      '11111111-1111-4111-8111-111111111111', 'Fake', ts::timestamptz, ts::timestamptz);
    raise exception 'FAIL: B inserted a row owned by A';
  exception when insufficient_privilege then null;
  end;
end;
$$;

rollback;

select 'ALL CHECKS PASSED' as result;
