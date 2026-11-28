-- TindahanTrack Phase 23: a cash sale can name its customer too.
-- Run once in Supabase: SQL Editor -> New query -> paste -> Run.
-- Safe to run again.

-- Before: utang <=> customer. Now: utang needs a customer; cash may have one.
alter table public.sales drop constraint if exists sales_utang_has_customer;
alter table public.sales
  add constraint sales_utang_has_customer
  check (payment_method <> 'utang' or customer_id is not null);

-- Quick check: should return one row.
select conname from pg_constraint where conname = 'sales_utang_has_customer';
