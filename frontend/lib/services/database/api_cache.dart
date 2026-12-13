import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'app_database.dart';

class CachedValue {
  final dynamic value;
  final DateTime savedAt;
  const CachedValue(this.value, this.savedAt);
}

/// Stores the last successful JSON answer of read-only endpoints so a student can still open
/// their classes, assignments and announcements without a connection. Keys are scoped per user.
class ApiCache {
  final AppDatabase db;
  ApiCache(this.db);

  Future<void> put(String key, Object? value) async {
    final d = await db.database;
    await d.insert(
      AppDatabase.cacheTable,
      {
        'cacheKey': key,
        'body': jsonEncode(value),
        'savedAt': DateTime.now().toUtc().toIso8601String()
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<CachedValue?> get(String key) async {
    final d = await db.database;
    final rows = await d.query(AppDatabase.cacheTable,
        where: 'cacheKey = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    try {
      return CachedValue(jsonDecode(rows.first['body'] as String),
          DateTime.parse(rows.first['savedAt'] as String));
    } catch (_) {
      return null; // corrupt row: behave as "not cached"
    }
  }

  Future<void> clearUser(String userId) async {
    final d = await db.database;
    await d.delete(AppDatabase.cacheTable,
        where: 'cacheKey LIKE ?', whereArgs: ['$userId|%']);
  }
}
