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
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE cache(k TEXT PRIMARY KEY, v TEXT NOT NULL)',
        ),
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
}
