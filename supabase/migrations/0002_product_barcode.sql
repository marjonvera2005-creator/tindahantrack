alter table public.products
  add column if not exists barcode text
    check (barcode is null or char_length(barcode) between 1 and 64);

-- One product per barcode for each owner (removed products free it).
create unique index if not exists ux_products_barcode
  on public.products (owner_id, barcode)
  where barcode is not null and deleted_at is null;

-- Same as 0001, plus the barcode column.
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
        min_stock_milli, image_path, barcode, status, created_at, updated_at,
        deleted_at, version)
      values (inc.id, me, inc.category_id, inc.name, inc.unit,
        inc.purchase_price_centavos, inc.selling_price_centavos,
        inc.stock_qty_milli, inc.min_stock_milli, inc.image_path, inc.barcode,
        inc.status, inc.created_at, inc.updated_at, inc.deleted_at,
        inc.version);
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
        barcode = inc.barcode,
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

-- Quick check: should return one row named "barcode".
select column_name from information_schema.columns
where table_schema = 'public' and table_name = 'products'
  and column_name = 'barcode';
