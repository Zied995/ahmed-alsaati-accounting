import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/transaction_model.dart';

class DbService {
  DbService._();
  static final DbService instance = DbService._();

  static const _dbName = 'ahmed_alsaati.db';
  static const _txTable = 'transactions';
  static const _salTable = 'salaries';
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final path = p.join(dbDir, _dbName);
    _db = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_txTable (
            id TEXT PRIMARY KEY,
            ref TEXT,
            type TEXT NOT NULL,
            currency TEXT NOT NULL,
            amount REAL NOT NULL,
            title TEXT NOT NULL,
            category TEXT,
            whatsapp TEXT,
            dateTime TEXT NOT NULL,
            note TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE $_salTable (
            id TEXT PRIMARY KEY,
            ref TEXT,
            employee TEXT NOT NULL,
            currency TEXT NOT NULL,
            amount REAL NOT NULL,
            salaryMonth TEXT,
            status TEXT NOT NULL,
            whatsapp TEXT,
            dateTime TEXT NOT NULL,
            note TEXT
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE $_txTable ADD COLUMN whatsapp TEXT');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS $_salTable (
              id TEXT PRIMARY KEY,
              ref TEXT,
              employee TEXT NOT NULL,
              currency TEXT NOT NULL,
              amount REAL NOT NULL,
              salaryMonth TEXT,
              status TEXT NOT NULL,
              whatsapp TEXT,
              dateTime TEXT NOT NULL,
              note TEXT
            )
          ''');
        }
      },
    );
    return _db!;
  }

  Future<List<AccountingTx>> fetchAll() async {
    final db = await database;
    final rows = await db.query(_txTable, orderBy: 'dateTime DESC');
    return rows.map((r) => AccountingTx.fromMap(r)).toList();
  }

  Future<void> upsert(AccountingTx tx) async {
    final db = await database;
    await db.insert(_txTable, tx.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteById(String id) async {
    final db = await database;
    await db.delete(_txTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<SalaryRecord>> fetchAllSalaries() async {
    final db = await database;
    final rows = await db.query(_salTable, orderBy: 'dateTime DESC');
    return rows.map((r) => SalaryRecord.fromMap(r)).toList();
  }

  Future<void> upsertSalary(SalaryRecord record) async {
    final db = await database;
    await db.insert(_salTable, record.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSalaryById(String id) async {
    final db = await database;
    await db.delete(_salTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<String> exportJson({
    required String letterhead,
    double vaultUsd = 0,
    double vaultIqd = 0,
  }) async {
    final txs = await fetchAll();
    final sals = await fetchAllSalaries();
    final payload = {
      'app': 'أحمد الساعاتي لتوزيع الرواتب',
      'schemaVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'developer': 'جميع الحقوق محفوظة ل زيد اياد',
      'letterhead': letterhead,
      'vault': {'usd': vaultUsd, 'iqd': vaultIqd},
      'transactions': txs.map((e) => e.toMap()).toList(),
      'salaries': sals.map((e) => e.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<int> importJson(String rawJson) async {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final rawTxs = decoded['transactions'] as List<dynamic>? ?? [];
    final rawSals = decoded['salaries'] as List<dynamic>? ?? [];
    final txs = rawTxs
        .map((e) => AccountingTx.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final sals = rawSals
        .map((e) => SalaryRecord.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(_txTable);
      await txn.delete(_salTable);
      for (final tx in txs) {
        await txn.insert(_txTable, tx.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final s in sals) {
        await txn.insert(_salTable, s.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return txs.length + sals.length;
  }
}
