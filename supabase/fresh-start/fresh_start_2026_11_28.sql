-- TindahanTrack: START FRESH (all sales, utang and history back to 0).
-- Run in Supabase: SQL Editor -> New query -> paste -> Run
-- (choose "Run without RLS" if asked: this script locks its backup itself).
-- Safe to run more than once. Ran for real on 2026-11-28.
--
-- Keeps: products (with today's stock counts and prices), categories,
--        store settings, staff.
-- Clears: sales, receipts, returns, customers, utang payments, stock
--         alerts and stock history. Each product gets one new line
--         "Opening stock" equal to its current count.
-- A copy of everything cleared is kept in the private schema
-- backup_fresh_start_20261128 (not reachable from the app).
--
-- Only the account with the email below is touched.

begin;

-- 1. Backup (kept from an earlier run if it already exists)
create schema if not exists backup_fresh_start_20261128;
revoke all on schema backup_fresh_start_20261128 from public, anon, authenticated;

create table if not exists backup_fresh_start_20261128.sales as
  select * from public.sales
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
create table if not exists backup_fresh_start_20261128.sale_items as
  select * from public.sale_items
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
create table if not exists backup_fresh_start_20261128.stock_movements as
  select * from public.stock_movements
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
create table if not exists backup_fresh_start_20261128.notifications as
  select * from public.notifications
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
create table if not exists backup_fresh_start_20261128.customers as
  select * from public.customers
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
create table if not exists backup_fresh_start_20261128.customer_payments as
  select * from public.customer_payments
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
create table if not exists backup_fresh_start_20261128.products as
  select * from public.products
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');

alter table backup_fresh_start_20261128.sales enable row level security;
alter table backup_fresh_start_20261128.sale_items enable row level security;
alter table backup_fresh_start_20261128.stock_movements enable row level security;
alter table backup_fresh_start_20261128.notifications enable row level security;
alter table backup_fresh_start_20261128.customers enable row level security;
alter table backup_fresh_start_20261128.customer_payments enable row level security;
alter table backup_fresh_start_20261128.products enable row level security;

-- 2. Clear the test data
delete from public.notifications
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
delete from public.customer_payments
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
delete from public.stock_movements
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
delete from public.sale_items
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
delete from public.sales
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');
delete from public.customers
  where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com');

-- 3. Each product starts with "Opening stock" = its current count
insert into public.stock_movements (id, owner_id, product_id, movement_type,
  quantity_change_milli, previous_qty_milli, new_qty_milli, reason, created_at)
select gen_random_uuid(), p.owner_id, p.id, 'ADJUSTMENT',
  p.stock_qty_milli, 0, p.stock_qty_milli, 'Opening stock', now()
from public.products p
where p.owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com')
  and p.stock_qty_milli > 0;

commit;

-- 4. Check: sales_left and customers_left should be 0.
select
  (select count(*) from public.sales
     where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com')) as sales_left,
  (select count(*) from public.customers
     where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com')) as customers_left,
  (select count(*) from public.stock_movements
     where owner_id = (select id from auth.users where email = 'marjonvera2005@gmail.com')) as opening_stock_lines,
  (select count(*) from backup_fresh_start_20261128.sales) as sales_backed_up;
