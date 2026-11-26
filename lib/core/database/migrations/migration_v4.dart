/// Version 4 (utang / listahan): customers, their payments, and sales paid
/// with utang.
///
/// A customer's balance is never stored: it is utang sales (completed)
/// minus payments (not voided), so it can't drift out of step.
const List<String> migrationV4 = [
  '''
  CREATE TABLE customers (
    id                     TEXT PRIMARY KEY,
    owner_id               TEXT NOT NULL REFERENCES profiles(id),
    name                   TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 60),
    phone                  TEXT CHECK (phone IS NULL OR length(phone) BETWEEN 1 AND 20),
    note                   TEXT CHECK (note IS NULL OR length(note) <= 120),
    credit_limit_centavos  INTEGER
                             CHECK (credit_limit_centavos IS NULL OR credit_limit_centavos > 0),
    created_at             INTEGER NOT NULL,
    updated_at             INTEGER NOT NULL,
    deleted_at             INTEGER,
    version                INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
    sync_status            TEXT NOT NULL DEFAULT 'pending'
                             CHECK (sync_status IN ('pending','synced','failed')),
    sync_error             TEXT
  )
  ''',
  'CREATE INDEX ix_customers_owner ON customers(owner_id, deleted_at)',
  'CREATE INDEX ix_customers_sync ON customers(sync_status)',
  '''
  CREATE TABLE customer_payments (
    id               TEXT PRIMARY KEY,
    owner_id         TEXT NOT NULL REFERENCES profiles(id),
    customer_id      TEXT NOT NULL REFERENCES customers(id),
    amount_centavos  INTEGER NOT NULL CHECK (amount_centavos BETWEEN 1 AND 99999999999),
    note             TEXT CHECK (note IS NULL OR length(note) <= 120),
    paid_at          INTEGER NOT NULL,
    voided_at        INTEGER,
    created_at       INTEGER NOT NULL,
    updated_at       INTEGER NOT NULL,
    version          INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
    sync_status      TEXT NOT NULL DEFAULT 'pending'
                       CHECK (sync_status IN ('pending','synced','failed')),
    sync_error       TEXT
  )
  ''',
  'CREATE INDEX ix_payments_customer ON customer_payments(customer_id, paid_at)',
  'CREATE INDEX ix_payments_sync ON customer_payments(sync_status)',
  "ALTER TABLE sales ADD COLUMN payment_method TEXT NOT NULL DEFAULT 'cash' "
      "CHECK (payment_method IN ('cash','utang'))",
  'ALTER TABLE sales ADD COLUMN customer_id TEXT REFERENCES customers(id)',
  'CREATE INDEX ix_sales_customer ON sales(customer_id)',
];
