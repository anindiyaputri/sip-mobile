import 'dart:io';

import 'package:sqflite/sqflite.dart';

const libraryDatabaseName = 'sip_mobile_library.db';
const libraryDatabaseVersion = 2;

Future<Database> openLibraryDatabase({
  String? databasePath,
  DatabaseFactory? factory,
}) async {
  final effectiveFactory = factory ?? databaseFactory;
  final path =
      databasePath ??
      '${await effectiveFactory.getDatabasesPath()}'
          '${Platform.pathSeparator}$libraryDatabaseName';

  return effectiveFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: libraryDatabaseVersion,
      onConfigure: (database) => database.execute('PRAGMA foreign_keys = ON'),
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE books (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            author TEXT NOT NULL,
            category TEXT NOT NULL,
            copies INTEGER NOT NULL CHECK (copies >= 0)
          )
        ''');
        await database.execute('''
          CREATE TABLE members (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            phone TEXT NOT NULL,
            email TEXT NOT NULL COLLATE NOCASE UNIQUE,
            member_type TEXT NOT NULL DEFAULT 'Siswa',
            kelas TEXT NOT NULL DEFAULT ''
          )
        ''');
        await database.execute('''
          CREATE TABLE loans (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            book_id INTEGER NOT NULL REFERENCES books(id) ON DELETE RESTRICT,
            member_id INTEGER NOT NULL REFERENCES members(id) ON DELETE RESTRICT,
            book_title TEXT NOT NULL,
            member_name TEXT NOT NULL,
            borrowed_at TEXT NOT NULL,
            due_at TEXT NOT NULL,
            quantity INTEGER NOT NULL CHECK (quantity > 0),
            status TEXT NOT NULL CHECK (status IN ('Dipinjam', 'Dikembalikan')),
            returned_at TEXT,
            owner_user_id TEXT,
            recorded_by TEXT,
            CHECK (
              (status = 'Dipinjam' AND returned_at IS NULL) OR
              (status = 'Dikembalikan' AND returned_at IS NOT NULL)
            )
          )
        ''');
        await _createUsersTable(database);
        await database.execute('''
          CREATE TABLE app_metadata (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
        await database.execute(
          'CREATE INDEX loans_member_id_idx ON loans(member_id)',
        );
        await database.execute(
          'CREATE INDEX loans_book_id_idx ON loans(book_id)',
        );
        await database.execute(
          'CREATE INDEX loans_borrowed_at_idx ON loans(borrowed_at)',
        );
        await database.execute(
          'CREATE INDEX loans_returned_at_idx ON loans(returned_at)',
        );
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _addColumnIfMissing(
            database,
            table: 'members',
            column: 'member_type',
            definition: "TEXT NOT NULL DEFAULT 'Siswa'",
          );
          await _addColumnIfMissing(
            database,
            table: 'members',
            column: 'kelas',
            definition: "TEXT NOT NULL DEFAULT ''",
          );
          await _addColumnIfMissing(
            database,
            table: 'loans',
            column: 'recorded_by',
            definition: 'TEXT',
          );
          await _createUsersTable(database);
        }
      },
    ),
  );
}

Future<void> _createUsersTable(Database database) async {
  await database.execute('''
    CREATE TABLE IF NOT EXISTS users (
      id TEXT PRIMARY KEY,
      login TEXT NOT NULL COLLATE NOCASE UNIQUE,
      role TEXT NOT NULL CHECK (role IN ('petugas', 'siswa')),
      member_id INTEGER UNIQUE,
      salt TEXT NOT NULL,
      password_hash TEXT NOT NULL
    )
  ''');
}

Future<void> _addColumnIfMissing(
  Database database, {
  required String table,
  required String column,
  required String definition,
}) async {
  final info = await database.rawQuery('PRAGMA table_info($table)');
  final exists = info.any((row) => row['name'] == column);
  if (!exists) {
    await database.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }
}
