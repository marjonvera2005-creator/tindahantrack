/// Version 1 of the local SQLite schema (docs/PHASE-1-PLAN.md section 7).
///
/// Kept compatible with SQLite 3.8 (Android 6): no UPSERT, no RETURNING,
/// no window functions. Partial indexes are fine (3.8.0+).
///
/// Units: money = integer centavos, quantities = integer milli-units,
/// times = integer epoch milliseconds (UTC).
const List<String> migrationV1 = [
  '''
  CREATE TABLE profiles (
    id          TEXT PRIMARY KEY,
    email       TEXT NOT NULL,
    created_at  INTEGER NOT NULL,
    updated_at  INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE settings (
    owner_id             TEXT PRIMARY KEY REFERENCES profiles(id),
    store_name           TEXT NOT NULL
                           CHECK (length(trim(store_name)) BETWEEN 1 AND 60),
    currency_code        TEXT NOT NULL DEFAULT 'PHP' CHECK (currency_code = 'PHP'),
    notify_low_stock     INTEGER NOT NULL DEFAULT 1 CHECK (notify_low_stock IN (0,1)),
    notify_out_of_stock  INTEGER NOT NULL DEFAULT 1 CHECK (notify_out_of_stock IN (0,1)),
    created_at           INTEGER NOT NULL,
    updated_at           INTEGER NOT NULL,
    version              INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
    sync_status          TEXT NOT NULL DEFAULT 'pending'
                           CHECK (sync_status IN ('pending','synced','failed')),
    sync_error           TEXT
  )
  ''',
  '''
  CREATE TABLE categories (
    id           TEXT PRIMARY KEY,
    owner_id     TEXT NOT NULL REFERENCES profiles(id),
    name         TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 40),
    created_at   INTEGER NOT NULL,
    updated_at   INTEGER NOT NULL,
    deleted_at   INTEGER,
    version      INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
    sync_status  TEXT NOT NULL DEFAULT 'pending'
                   CHECK (sync_status IN ('pending','synced','failed')),
    sync_error   TEXT
  )
  ''',
  '''
  CREATE UNIQUE INDEX ux_categories_owner_name
    ON categories(owner_id, name COLLATE NOCASE) WHERE deleted_at IS NULL
  ''',
  '''
  CREATE TABLE products (
    id                       TEXT PRIMARY KEY,
    owner_id                 TEXT NOT NULL REFERENCES profiles(id),
    category_id              TEXT REFERENCES categories(id),
    name                     TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 80),
    unit                     TEXT NOT NULL
                               CHECK (unit IN ('pc','pack','bottle','box','sachet','kg','g')),
    purchase_price_centavos  INTEGER NOT NULL DEFAULT 0
                               CHECK (purchase_price_centavos BETWEEN 0 AND 99999999),
    selling_price_centavos   INTEGER NOT NULL
                               CHECK (selling_price_centavos BETWEEN 1 AND 99999999),
    stock_qty_milli          INTEGER NOT NULL DEFAULT 0
                               CHECK (stock_qty_milli BETWEEN 0 AND 999999999),
    min_stock_milli          INTEGER NOT NULL DEFAULT 0
                               CHECK (min_stock_milli BETWEEN 0 AND 999999999),
    image_path               TEXT,
    status                   TEXT NOT NULL DEFAULT 'active'
                               CHECK (status IN ('active','archived')),
    created_at               INTEGER NOT NULL,
    updated_at               INTEGER NOT NULL,
    deleted_at               INTEGER,
    version                  INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
    sync_status              TEXT NOT NULL DEFAULT 'pending'
                               CHECK (sync_status IN ('pending','synced','failed')),
    sync_error               TEXT,
    CHECK (unit IN ('kg','g')
           OR (stock_qty_milli % 1000 = 0 AND min_stock_milli % 1000 = 0))
  )
  ''',
  'CREATE INDEX ix_products_owner_status ON products(owner_id, status)',
  'CREATE INDEX ix_products_category ON products(category_id)',
  'CREATE INDEX ix_products_name ON products(name COLLATE NOCASE)',
  'CREATE INDEX ix_products_sync ON products(sync_status)',
  '''
  CREATE TABLE sales (
    id                        TEXT PRIMARY KEY,
    owner_id                  TEXT NOT NULL REFERENCES profiles(id),
    transaction_no            TEXT NOT NULL,
    transaction_at            INTEGER NOT NULL,
    total_centavos            INTEGER NOT NULL CHECK (total_centavos >= 0),
    amount_received_centavos  INTEGER,
    change_centavos           INTEGER,
    item_count                INTEGER NOT NULL CHECK (item_count > 0),
    source                    TEXT NOT NULL DEFAULT 'sale_form'
                                CHECK (source IN ('sale_form','reduce_stock')),
    status                    TEXT NOT NULL DEFAULT 'completed'
                                CHECK (status IN ('completed','reversed')),
    reversed_at               INTEGER,
    reversal_reason           TEXT,
    created_at                INTEGER NOT NULL,
    updated_at                INTEGER NOT NULL,
    version                   INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
    sync_status               TEXT NOT NULL DEFAULT 'pending'
                                CHECK (sync_status IN ('pending','synced','failed')),
    sync_error                TEXT,
    UNIQUE (owner_id, transaction_no),
    CHECK (
      (amount_received_centavos IS NULL AND change_centavos IS NULL)
      OR (amount_received_centavos >= total_centavos
          AND change_centavos = amount_received_centavos - total_centavos)
    ),
    CHECK ((status = 'reversed') = (reversed_at IS NOT NULL))
  )
  ''',
  'CREATE INDEX ix_sales_owner_time ON sales(owner_id, transaction_at)',
  'CREATE INDEX ix_sales_sync ON sales(sync_status)',
  '''
  CREATE TABLE sale_items (
    id                     TEXT PRIMARY KEY,
    sale_id                TEXT NOT NULL REFERENCES sales(id),
    owner_id               TEXT NOT NULL REFERENCES profiles(id),
    product_id             TEXT NOT NULL REFERENCES products(id),
    product_name_snapshot  TEXT NOT NULL,
    unit_snapshot          TEXT NOT NULL
                             CHECK (unit_snapshot IN ('pc','pack','bottle','box','sachet','kg','g')),
    quantity_milli         INTEGER NOT NULL CHECK (quantity_milli BETWEEN 1 AND 999999999),
    unit_price_centavos    INTEGER NOT NULL CHECK (unit_price_centavos BETWEEN 0 AND 99999999),
    unit_cost_centavos     INTEGER NOT NULL CHECK (unit_cost_centavos BETWEEN 0 AND 99999999),
    subtotal_centavos      INTEGER NOT NULL,
    created_at             INTEGER NOT NULL,
    UNIQUE (sale_id, product_id),
    CHECK (subtotal_centavos = (unit_price_centavos * quantity_milli + 500) / 1000)
  )
  ''',
  'CREATE INDEX ix_sale_items_sale ON sale_items(sale_id)',
  'CREATE INDEX ix_sale_items_product ON sale_items(product_id)',
  '''
  CREATE TABLE stock_movements (
    id                     TEXT PRIMARY KEY,
    owner_id               TEXT NOT NULL REFERENCES profiles(id),
    product_id             TEXT NOT NULL REFERENCES products(id),
    movement_type          TEXT NOT NULL
                             CHECK (movement_type IN ('SALE','RESTOCK','ADJUSTMENT','SALE_REVERSAL')),
    quantity_change_milli  INTEGER NOT NULL CHECK (quantity_change_milli <> 0),
    previous_qty_milli     INTEGER NOT NULL CHECK (previous_qty_milli >= 0),
    new_qty_milli          INTEGER NOT NULL CHECK (new_qty_milli >= 0),
    unit_cost_centavos     INTEGER CHECK (unit_cost_centavos IS NULL OR unit_cost_centavos >= 0),
    reason                 TEXT CHECK (reason IS NULL OR length(reason) <= 120),
    sale_id                TEXT REFERENCES sales(id),
    created_at             INTEGER NOT NULL,
    sync_status            TEXT NOT NULL DEFAULT 'pending'
                             CHECK (sync_status IN ('pending','synced','failed')),
    sync_error             TEXT,
    CHECK (new_qty_milli = previous_qty_milli + quantity_change_milli),
    CHECK (
      (movement_type IN ('RESTOCK','SALE_REVERSAL') AND quantity_change_milli > 0)
      OR (movement_type = 'SALE' AND quantity_change_milli < 0)
      OR (movement_type = 'ADJUSTMENT')
    ),
    CHECK ((movement_type IN ('SALE','SALE_REVERSAL')) = (sale_id IS NOT NULL))
  )
  ''',
  'CREATE INDEX ix_movements_product_time ON stock_movements(product_id, created_at)',
  'CREATE INDEX ix_movements_owner_time ON stock_movements(owner_id, created_at)',
  'CREATE INDEX ix_movements_sync ON stock_movements(sync_status)',
  '''
  CREATE TABLE notifications (
    id                 TEXT PRIMARY KEY,
    owner_id           TEXT NOT NULL REFERENCES profiles(id),
    product_id         TEXT NOT NULL REFERENCES products(id),
    notification_type  TEXT NOT NULL
                         CHECK (notification_type IN ('LOW_STOCK','OUT_OF_STOCK')),
    message            TEXT NOT NULL,
    stock_qty_milli    INTEGER NOT NULL CHECK (stock_qty_milli >= 0),
    is_read            INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0,1)),
    created_at         INTEGER NOT NULL,
    updated_at         INTEGER NOT NULL,
    version            INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
    sync_status        TEXT NOT NULL DEFAULT 'pending'
                         CHECK (sync_status IN ('pending','synced','failed')),
    sync_error         TEXT
  )
  ''',
  'CREATE INDEX ix_notifications_time ON notifications(owner_id, created_at)',
  'CREATE INDEX ix_notifications_read ON notifications(is_read)',

  // ---- Local-only tables (never synced) ----
  '''
  CREATE TABLE product_alert_state (
    product_id  TEXT PRIMARY KEY REFERENCES products(id),
    state       TEXT NOT NULL CHECK (state IN ('AVAILABLE','LOW','OUT')),
    changed_at  INTEGER NOT NULL
  )
  ''',
  '''
  CREATE TABLE app_meta (
    key    TEXT PRIMARY KEY,
    value  TEXT NOT NULL
  )
  ''',
  '''
  CREATE TABLE sync_conflicts (
    id           TEXT PRIMARY KEY,
    table_name   TEXT NOT NULL,
    record_id    TEXT NOT NULL,
    local_json   TEXT NOT NULL,
    remote_json  TEXT NOT NULL,
    detected_at  INTEGER NOT NULL,
    resolved_at  INTEGER,
    resolution   TEXT CHECK (resolution IS NULL OR resolution IN ('keep_local','keep_remote'))
  )
  ''',
];
