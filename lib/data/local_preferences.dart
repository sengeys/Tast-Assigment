import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'db.dart';

class LocalPreferences {
  LocalPreferences._();

  static final LocalPreferences instance = LocalPreferences._();
  static const _prefix = 'preference:';
  static const _migrationKey = 'preferences_migrated';
  static const _boolKeys = ['taskNotificationsEnabled'];
  static const _intKeys = ['appThemeSeedIndex', 'taskNotificationLeadMinutes'];
  static const _listKeys = [
    'reminderPresets',
    'notificationInbox',
    'pendingNotificationInbox',
    'statsHiddenFestivalTitles',
  ];

  late final Future<void> _migration = _migrate();

  Future<void> _migrate() async {
    final database = await Db.instance;
    final migrated = await database.query(
      'app_meta',
      where: 'key = ?',
      whereArgs: [_migrationKey],
      limit: 1,
    );
    if (migrated.isNotEmpty) return;

    final legacy = SharedPreferencesAsync();
    final values = <String, Object>{};
    for (final key in _boolKeys) {
      final value = await legacy.getBool(key);
      if (value != null) values[key] = value;
    }
    for (final key in _intKeys) {
      final value = await legacy.getInt(key);
      if (value != null) values[key] = value;
    }
    for (final key in _listKeys) {
      final value = await legacy.getStringList(key);
      if (value != null) values[key] = value;
    }

    await database.transaction((txn) async {
      for (final entry in values.entries) {
        await txn.insert(
          'app_meta',
          {'key': '$_prefix${entry.key}', 'value': jsonEncode(entry.value)},
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await txn.insert(
        'app_meta',
        {'key': _migrationKey, 'value': '1'},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    });
  }

  Future<Object?> _get(String key) async {
    await _migration;
    final rows = await (await Db.instance).query(
      'app_meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['$_prefix$key'],
      limit: 1,
    );
    return rows.isEmpty ? null : jsonDecode(rows.single['value'] as String);
  }

  Future<void> _set(String key, Object value) async {
    await _migration;
    await (await Db.instance).insert(
      'app_meta',
      {'key': '$_prefix$key', 'value': jsonEncode(value)},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<bool?> getBool(String key) async => (await _get(key)) as bool?;
  Future<int?> getInt(String key) async => (await _get(key)) as int?;
  Future<String?> getString(String key) async => (await _get(key)) as String?;
  Future<List<String>?> getStringList(String key) async {
    final value = await _get(key);
    return value == null ? null : List<String>.from(value as List);
  }

  Future<void> setBool(String key, bool value) => _set(key, value);
  Future<void> setInt(String key, int value) => _set(key, value);
  Future<void> setString(String key, String value) => _set(key, value);
  Future<void> setStringList(String key, List<String> value) =>
      _set(key, value);
}
