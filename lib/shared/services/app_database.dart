import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({this.databaseName = 'wakeproof.db'});

  final String databaseName;
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) {
      return existing;
    }
    final dbPath = await getDatabasesPath();
    final database = await openDatabase(
      path.join(dbPath, databaseName),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE alarms (
            id TEXT PRIMARY KEY,
            hour INTEGER NOT NULL,
            minute INTEGER NOT NULL,
            repeat_days TEXT NOT NULL,
            label TEXT NOT NULL,
            enabled INTEGER NOT NULL,
            difficulty TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE wake_sessions (
            id TEXT PRIMARY KEY,
            alarm_id TEXT NOT NULL,
            triggered_at TEXT NOT NULL,
            completed_at TEXT,
            attempt_count INTEGER NOT NULL,
            passed INTEGER,
            failure_reason TEXT,
            duration_ms INTEGER,
            platform TEXT NOT NULL
          )
        ''');
      },
    );
    _database = database;
    return database;
  }
}
