/// Version 5 (staff): helpers who open the app with their own PIN, and
/// which of them recorded each sale.
///
/// A staff PIN is kept only as a salted slow hash. It is backed up so the
/// same PIN works on the store's other phone.
const List<String> migrationV5 = [
  '''
  CREATE TABLE staff (
    id            TEXT PRIMARY KEY,
    owner_id      TEXT NOT NULL REFERENCES profiles(id),
    name          TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 40),
    pin_hash      TEXT NOT NULL,
    created_at    INTEGER NOT NULL,
    updated_at    INTEGER NOT NULL,
    deleted_at    INTEGER,
    version       INTEGER NOT NULL DEFAULT 1 CHECK (version >= 1),
    sync_status   TEXT NOT NULL DEFAULT 'pending'
                    CHECK (sync_status IN ('pending','synced','failed')),
    sync_error    TEXT
  )
  ''',
  'CREATE INDEX ix_staff_owner ON staff(owner_id, deleted_at)',
  'CREATE INDEX ix_staff_sync ON staff(sync_status)',
  'ALTER TABLE sales ADD COLUMN staff_id TEXT REFERENCES staff(id)',
];
