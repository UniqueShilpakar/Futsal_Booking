import 'dart:convert';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class BookingCache {
  BookingCache._();

  static final BookingCache instance = BookingCache._();
  Future<Database>? _database;

  Future<Database> get database => _database ??= _openDatabase();

  Future<Database> _openDatabase() async => openDatabase(
        join(await getDatabasesPath(), 'cache.db'),
        version: 2,
        onCreate: (db, _) async {
          await db.execute(
            'CREATE TABLE cache(k TEXT PRIMARY KEY, v TEXT NOT NULL)',
          );
          await db.execute(
            'CREATE TABLE saved_courts('
            'email TEXT NOT NULL, court_id INTEGER NOT NULL, '
            'PRIMARY KEY (email, court_id))',
          );
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'CREATE TABLE saved_courts('
              'email TEXT NOT NULL, court_id INTEGER NOT NULL, '
              'PRIMARY KEY (email, court_id))',
            );
          }
        },
      );

  Future<void> saveBookings(
      String email, List<Map<String, dynamic>> bookings) async {
    final db = await database;
    await db.insert(
      'cache',
      {'k': email, 'v': jsonEncode(bookings)},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>?> readBookings(String email) async {
    final db = await database;
    final rows = await db.query(
      'cache',
      columns: ['v'],
      where: 'k = ?',
      whereArgs: [email],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final decoded = jsonDecode(rows.first['v'] as String) as List<dynamic>;
    return decoded
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Set<int>> readSavedCourtIds(String email) async {
    final db = await database;
    final rows = await db.query(
      'saved_courts',
      columns: ['court_id'],
      where: 'email = ?',
      whereArgs: [email],
    );
    return rows.map((row) => row['court_id'] as int).toSet();
  }

  Future<void> setCourtSaved({
    required String email,
    required int courtId,
    required bool saved,
  }) async {
    final db = await database;
    if (saved) {
      await db.insert(
        'saved_courts',
        {'email': email, 'court_id': courtId},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      return;
    }

    await db.delete(
      'saved_courts',
      where: 'email = ? AND court_id = ?',
      whereArgs: [email, courtId],
    );
  }
}
