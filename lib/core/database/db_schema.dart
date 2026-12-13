/// Nama tabel SQLite lokal yang sejajar dengan skema MySQL backend.
class DbTables {
  DbTables._();

  static const String users = 'users';
  static const String locations = 'locations';
  static const String salesSessions = 'sales_sessions';
  static const String locationFixedCosts = 'location_fixed_costs';
  static const String expenses = 'expenses';
  static const String expenseLimits = 'expense_limits';
  static const String products = 'products';
  static const String locationPrices = 'location_prices';
  static const String sales = 'sales';
  static const String profitTargets = 'profit_targets';

  // Tabel cache mode server (REST API) yang dipakai RemotePenjualanRepository (Modul 3).
  static const String remoteProducts = 'remote_products';
  static const String remoteLocationPrices = 'remote_location_prices';
  static const String remoteSales = 'remote_sales';

  static const List<String> all = [
    users,
    locations,
    salesSessions,
    locationFixedCosts,
    expenses,
    expenseLimits,
    products,
    locationPrices,
    sales,
    profitTargets,
  ];
}

/// Skema database SQLite lokal LapakPindah (NFR-01 & NFR-05).
///
/// Konvensi bersama (selaras dengan backend MySQL):
/// - ID bertipe INTEGER PRIMARY KEY AUTOINCREMENT.
/// - Uang disimpan sebagai INTEGER Rupiah (tanpa pecahan desimal).
/// - Waktu disimpan sebagai teks ISO 8601 UTC.
/// - Boolean disimpan sebagai INTEGER (0 / 1).
/// - Relasi antar modul dijaga dengan FOREIGN KEY (`PRAGMA foreign_keys = ON`).
class DbSchema {
  DbSchema._();

  static const String dbFileName = 'lapakpindah.db';
  static const int version = 2;

  /// Tabel cache khusus mode server untuk Modul 3 (Penjualan) yang ditambahkan pada v2.
  static const List<String> v2MigrationStatements = [
    '''
    CREATE TABLE IF NOT EXISTS remote_products (
      id            INTEGER PRIMARY KEY,
      name          TEXT    NOT NULL,
      selling_price INTEGER NOT NULL,
      is_active     INTEGER NOT NULL DEFAULT 1
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS remote_location_prices (
      id          INTEGER PRIMARY KEY,
      product_id  INTEGER NOT NULL,
      location_id TEXT    NOT NULL,
      price       INTEGER NOT NULL
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS remote_sales (
      id          INTEGER PRIMARY KEY,
      session_id  TEXT    NOT NULL,
      product_id  INTEGER NOT NULL,
      quantity    INTEGER NOT NULL,
      unit_price  INTEGER NOT NULL,
      recorded_at TEXT    NOT NULL
    )
    ''',
  ];

  static const List<String> createStatements = [
    // 00 — Auth (Koordinator)
    '''
    CREATE TABLE IF NOT EXISTS users (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      display_name TEXT    NOT NULL,
      phone        TEXT    NOT NULL UNIQUE,
      email        TEXT    NULL UNIQUE,
      pin_hash     TEXT    NOT NULL,
      created_at   TEXT    NOT NULL DEFAULT (datetime('now'))
    )
    ''',

    // 01 — Modul 1: Lokasi & Sesi Jualan
    '''
    CREATE TABLE IF NOT EXISTS locations (
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id    INTEGER NOT NULL,
      name       TEXT    NOT NULL,
      note       TEXT    NULL,
      latitude   REAL    NULL,
      longitude  REAL    NULL,
      created_at TEXT    NOT NULL DEFAULT (datetime('now')),
      updated_at TEXT    NOT NULL DEFAULT (datetime('now')),
      FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS sales_sessions (
      id                  INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id             INTEGER NOT NULL,
      location_id         INTEGER NOT NULL,
      opened_at           TEXT    NOT NULL,
      planned_close_at    TEXT    NOT NULL,
      closed_at           TEXT    NULL,
      status              TEXT    NOT NULL DEFAULT 'aktif'
                          CHECK (status IN ('aktif', 'selesai')),
      limit_notified      INTEGER NOT NULL DEFAULT 0,
      break_even_notified INTEGER NOT NULL DEFAULT 0,
      FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
      FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE RESTRICT
    )
    ''',
    // Partial unique index: satu pengguna hanya boleh punya 1 sesi aktif (NFR-05).
    '''
    CREATE UNIQUE INDEX IF NOT EXISTS uq_one_active_session
      ON sales_sessions (user_id)
      WHERE status = 'aktif'
    ''',

    // 02 — Modul 2: Pengeluaran & Bukti Nota
    '''
    CREATE TABLE IF NOT EXISTS location_fixed_costs (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      location_id INTEGER NOT NULL,
      description TEXT    NOT NULL,
      amount      INTEGER NOT NULL,
      FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS expenses (
      id                INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id        INTEGER NOT NULL,
      description       TEXT    NOT NULL,
      amount            INTEGER NOT NULL,
      category          TEXT    NOT NULL,
      receipt_photo_url TEXT    NULL,
      is_fixed_cost     INTEGER NOT NULL DEFAULT 0,
      recorded_at       TEXT    NOT NULL,
      FOREIGN KEY (session_id) REFERENCES sales_sessions (id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS expense_limits (
      session_id   INTEGER PRIMARY KEY,
      limit_amount INTEGER NOT NULL,
      FOREIGN KEY (session_id) REFERENCES sales_sessions (id) ON DELETE CASCADE
    )
    ''',

    // 03 — Modul 3: Pencatatan Penjualan
    '''
    CREATE TABLE IF NOT EXISTS products (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id       INTEGER NOT NULL,
      name          TEXT    NOT NULL,
      selling_price INTEGER NOT NULL,
      is_active     INTEGER NOT NULL DEFAULT 1,
      FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS location_prices (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      product_id  INTEGER NOT NULL,
      location_id INTEGER NOT NULL,
      price       INTEGER NOT NULL,
      FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE,
      FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE CASCADE,
      UNIQUE (product_id, location_id)
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS sales (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id  INTEGER NOT NULL,
      product_id  INTEGER NOT NULL,
      quantity    INTEGER NOT NULL,
      unit_price  INTEGER NOT NULL,
      recorded_at TEXT    NOT NULL,
      FOREIGN KEY (session_id) REFERENCES sales_sessions (id) ON DELETE CASCADE,
      FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT
    )
    ''',

    // 04 — Modul 4: Evaluasi Lokasi
    '''
    CREATE TABLE IF NOT EXISTS profit_targets (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      location_id INTEGER NOT NULL UNIQUE,
      amount      INTEGER NOT NULL,
      FOREIGN KEY (location_id) REFERENCES locations (id) ON DELETE CASCADE
    )
    ''',
    ...v2MigrationStatements,
  ];
}
