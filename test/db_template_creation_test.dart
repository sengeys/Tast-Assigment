import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:task_assignment/data/db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('template creation dates survive migration and edits', () async {
    final directory = await Directory.systemTemp.createTemp('template_dates_');
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.setDatabasesPath(directory.path);
    final oldDatabase = await openDatabase(
      '${directory.path}${Platform.pathSeparator}task_assign.db',
      version: 16,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE templates(id INTEGER PRIMARY KEY, title TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE schedule_sessions('
          'id INTEGER PRIMARY KEY, owner_type TEXT NOT NULL, '
          'owner_id INTEGER NOT NULL, task_date TEXT NOT NULL, '
          'start_time TEXT NOT NULL, end_time TEXT NOT NULL)',
        );
        await db.insert('templates', {'id': 1, 'title': 'Legacy'});
      },
    );
    await oldDatabase.close();

    final database = await Db.instance;
    try {
      final legacy = (await database.query(
        'templates',
        where: 'id = ?',
        whereArgs: [1],
      )).single;
      expect(legacy['created_at'], isNull);

      final before = DateTime.now();
      final id = await Db.saveTemplate({'title': 'New'}, []);
      final created = (await database.query(
        'templates',
        where: 'id = ?',
        whereArgs: [id],
      )).single['created_at'] as String;
      final createdAt = DateTime.parse(created);
      expect(createdAt.isBefore(before), isFalse);
      expect(createdAt.isAfter(DateTime.now()), isFalse);

      await Db.saveTemplate({'title': 'Edited'}, [], id: id);
      final edited = (await database.query(
        'templates',
        where: 'id = ?',
        whereArgs: [id],
      )).single;
      expect(edited['title'], 'Edited');
      expect(edited['created_at'], created);

      await Db.saveTemplate({'title': 'Legacy edited'}, [], id: 1);
      final editedLegacy = (await database.query(
        'templates',
        where: 'id = ?',
        whereArgs: [1],
      )).single;
      expect(editedLegacy['created_at'], isNull);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
