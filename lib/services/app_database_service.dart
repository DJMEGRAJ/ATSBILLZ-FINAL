import 'dart:async';
import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../core/app_theme_and_3d.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const String _dbName = 'ats_billz_v1.db';
  static const int _dbVersion = 2;

  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    return openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await _createTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await _createTables(db);
        if (oldVersion < 2) {
          await _ensureColumn(db, 'companies', 'cloud_sync_uid', 'TEXT');
          await _ensureColumn(db, 'companies', 'owner_email', 'TEXT');
          await _ensureColumn(db, 'companies', 'is_active', 'INTEGER DEFAULT 1');
          await _ensureColumn(db, 'vouchers', 'is_cancelled', 'INTEGER DEFAULT 0');
          await _ensureColumn(db, 'vouchers', 'payload_json', 'TEXT');
        }
      },
    );
  }

  Future<void> _ensureColumn(Database db, String table, String col, String colDef) async {
    try {
      final info = await db.rawQuery('PRAGMA table_info($table)');
      final exists = info.any((r) => (r['name']?.toString() ?? '') == col);
      if (!exists) {
        await db.execute('ALTER TABLE $table ADD COLUMN $col $colDef');
      }
    } catch (_) {}
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS companies (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        gstin TEXT DEFAULT '',
        pan TEXT DEFAULT '',
        phone TEXT DEFAULT '',
        email TEXT DEFAULT '',
        address TEXT DEFAULT '',
        city TEXT DEFAULT '',
        state_name TEXT DEFAULT 'Maharashtra',
        state_code INTEGER DEFAULT 27,
        pin_code TEXT DEFAULT '',
        bank_name TEXT DEFAULT '',
        account_no TEXT DEFAULT '',
        ifsc TEXT DEFAULT '',
        upi_id TEXT DEFAULT '',
        cloud_sync_uid TEXT DEFAULT '',
        owner_email TEXT DEFAULT '',
        is_active INTEGER DEFAULT 1,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS parties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        name TEXT NOT NULL,
        ledger_type TEXT DEFAULT 'Sundry Debtor',
        gstin TEXT DEFAULT '',
        phone TEXT DEFAULT '',
        email TEXT DEFAULT '',
        address TEXT DEFAULT '',
        city TEXT DEFAULT '',
        state_name TEXT DEFAULT 'Maharashtra',
        state_code INTEGER DEFAULT 27,
        pin_code TEXT DEFAULT '',
        opening_balance REAL DEFAULT 0.0,
        dr_cr TEXT DEFAULT 'Dr',
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        name TEXT NOT NULL,
        hsn_code TEXT DEFAULT '',
        uqc TEXT DEFAULT 'Nos',
        gst_rate REAL DEFAULT 18.0,
        sale_rate REAL DEFAULT 0.0,
        purchase_rate REAL DEFAULT 0.0,
        opening_qty REAL DEFAULT 0.0,
        opening_value REAL DEFAULT 0.0,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS vouchers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        company_id INTEGER,
        voucher_type TEXT NOT NULL,
        voucher_no TEXT NOT NULL,
        voucher_date TEXT NOT NULL,
        fy_year TEXT DEFAULT '',
        party_id INTEGER,
        party_name TEXT DEFAULT '',
        party_gstin TEXT DEFAULT '',
        taxable_amount REAL DEFAULT 0.0,
        cgst_amount REAL DEFAULT 0.0,
        sgst_amount REAL DEFAULT 0.0,
        igst_amount REAL DEFAULT 0.0,
        total_amount REAL DEFAULT 0.0,
        payment_mode TEXT DEFAULT 'Cash',
        remarks TEXT DEFAULT '',
        is_cancelled INTEGER DEFAULT 0,
        payload_json TEXT DEFAULT '{}',
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        action TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        created_at TEXT NOT NULL,
        synced INTEGER DEFAULT 0
      )
    ''');
  }

  Future<List<RowMap>> getCompanies() async {
    final db = await database;
    return db.query('companies', orderBy: 'id ASC');
  }

  Future<int> insertOrUpdateCompany(RowMap row) async {
    final db = await database;
    final clean = Map<String, dynamic>.from(row);
    clean['updated_at'] = DateTime.now().toIso8601String();
    final existingId = clean['id'];
    if (existingId != null && existingId is int && existingId > 0) {
      await db.update('companies', clean, where: 'id = ?', whereArgs: [existingId]);
      return existingId;
    }
    clean.remove('id');
    return db.insert('companies', clean);
  }

  Future<List<RowMap>> getParties({int? companyId}) async {
    final db = await database;
    if (companyId != null) {
      return db.query('parties', where: 'company_id = ?', whereArgs: [companyId], orderBy: 'name COLLATE NOCASE ASC');
    }
    return db.query('parties', orderBy: 'name COLLATE NOCASE ASC');
  }

  Future<int> insertOrUpdateParty(RowMap row) async {
    final db = await database;
    final clean = Map<String, dynamic>.from(row);
    clean['updated_at'] = DateTime.now().toIso8601String();
    final existingId = clean['id'];
    if (existingId != null && existingId is int && existingId > 0) {
      await db.update('parties', clean, where: 'id = ?', whereArgs: [existingId]);
      return existingId;
    }
    clean.remove('id');
    return db.insert('parties', clean);
  }

  Future<List<RowMap>> getItems({int? companyId}) async {
    final db = await database;
    if (companyId != null) {
      return db.query('items', where: 'company_id = ?', whereArgs: [companyId], orderBy: 'name COLLATE NOCASE ASC');
    }
    return db.query('items', orderBy: 'name COLLATE NOCASE ASC');
  }

  Future<int> insertOrUpdateItem(RowMap row) async {
    final db = await database;
    final clean = Map<String, dynamic>.from(row);
    clean['updated_at'] = DateTime.now().toIso8601String();
    final existingId = clean['id'];
    if (existingId != null && existingId is int && existingId > 0) {
      await db.update('items', clean, where: 'id = ?', whereArgs: [existingId]);
      return existingId;
    }
    clean.remove('id');
    return db.insert('items', clean);
  }

  Future<List<RowMap>> getVouchers({int? companyId, String? voucherType, String? fyYear}) async {
    final db = await database;
    final whereParts = <String>[];
    final args = <dynamic>[];
    if (companyId != null) {
      whereParts.add('company_id = ?');
      args.add(companyId);
    }
    if (voucherType != null && voucherType.trim().isNotEmpty && voucherType != 'All') {
      whereParts.add('voucher_type = ?');
      args.add(voucherType.trim());
    }
    if (fyYear != null && fyYear.trim().isNotEmpty && fyYear != 'All') {
      whereParts.add('fy_year = ?');
      args.add(fyYear.trim());
    }
    return db.query(
      'vouchers',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'id DESC',
    );
  }

  Future<int> insertOrUpdateVoucher(RowMap row) async {
    final db = await database;
    final clean = Map<String, dynamic>.from(row);
    clean['updated_at'] = DateTime.now().toIso8601String();
    if (clean['payload_json'] is! String) {
      clean['payload_json'] = jsonEncode(clean['payload_json'] ?? <String, dynamic>{});
    }
    final existingId = clean['id'];
    if (existingId != null && existingId is int && existingId > 0) {
      await db.update('vouchers', clean, where: 'id = ?', whereArgs: [existingId]);
      return existingId;
    }
    clean.remove('id');
    return db.insert('vouchers', clean);
  }

  Future<int> enqueueSync(String entityType, String entityId, String action, Map<String, dynamic> payload) async {
    final db = await database;
    return db.insert('sync_queue', {
      'entity_type': entityType,
      'entity_id': entityId,
      'action': action,
      'payload_json': jsonEncode(payload),
      'created_at': DateTime.now().toIso8601String(),
      'synced': 0,
    });
  }

  Future<List<RowMap>> getPendingSyncItems({int limit = 100}) async {
    final db = await database;
    return db.query('sync_queue', where: 'synced = 0', orderBy: 'id ASC', limit: limit);
  }

  Future<void> markSyncItemDone(int id) async {
    final db = await database;
    await db.update('sync_queue', {'synced': 1}, where: 'id = ?', whereArgs: [id]);
  }
}
