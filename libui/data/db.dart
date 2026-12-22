import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/access_control.dart';
import '../core/vassa.dart';
import 'legacy_db.dart';
import 'viewer_assignment_index.dart';

class AssignmentSaveData {
  const AssignmentSaveData({
    required this.history,
    required this.staff,
    required this.preachers,
    required this.preceptGivers,
  });

  final Map<String, Object?> history;
  final List<Map<String, Object?>> staff;
  final List<Map<String, Object?>> preachers;
  final List<Map<String, Object?>> preceptGivers;
}

class Db {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final Random _random = Random.secure();
  static final StreamController<Object> _writeErrors =
      StreamController<Object>.broadcast();
  static const _legacyImportKey = 'firebase_legacy_imported_';
  static const _authorizationProfileKey = 'firebase_authorization_profile_';
  static const _lastVassaUpdateKey = 'last_vassa_update_year';
  static AppAuthorization? _authorization;
  static int _lastIdSecond = 0;
  static int _idSequence = 0;
  static int _idOffset = _random.nextInt(1000000);

  static Stream<Object> get writeErrors => _writeErrors.stream;
  static AppAuthorization get authorization {
    final value = _authorization;
    if (value == null) {
      throw StateError('The signed-in account has not been authorized.');
    }
    return value;
  }

  static void reportError(Object error) => _writeErrors.add(error);

  static CollectionReference<Map<String, dynamic>> _collection(String table) =>
      _firestore.collection(table);

  static String _documentId(Object? id) => id.toString();

  static int _newId() {
    final second = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (second != _lastIdSecond) {
      _lastIdSecond = second;
      _idSequence = 0;
      _idOffset = _random.nextInt(1000000);
    }
    return second * 1000000 + ((_idOffset + _idSequence++) % 1000000);
  }

  static void _trackWrite(Future<void> write) {
    unawaited(write.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        _writeErrors.add(error);
      },
    ));
  }

  static Future<void> _commitOperations(
    List<void Function(WriteBatch)> operations, {
    bool waitForCommit = false,
  }) async {
    for (var start = 0; start < operations.length; start += 450) {
      final batch = _firestore.batch();
      for (final operation in operations.skip(start).take(450)) {
        operation(batch);
      }
      final commit = batch.commit();
      if (waitForCommit) {
        await commit;
      } else {
        _trackWrite(commit);
      }
    }
  }

  static Future<AppAuthorization> initializeForUser(String userId) async {
    final preferences = SharedPreferencesAsync();
    final authorizationKey = '$_authorizationProfileKey$userId';
    Map<String, dynamic>? authorizationData;
    try {
      final authorizationDocument = await _collection('authorized_users')
          .doc(userId)
          .get(const GetOptions(source: Source.server));
      authorizationData = authorizationDocument.data();
      if (authorizationData != null) {
        await preferences.setString(
          authorizationKey,
          jsonEncode({
            'enabled': authorizationData['enabled'],
            'role': authorizationData['role'],
            'staffId': authorizationData['staffId'],
          }),
        );
      }
    } on FirebaseException catch (error) {
      if (!const {
        'unavailable',
        'deadline-exceeded',
        'network-request-failed',
      }.contains(error.code)) {
        rethrow;
      }
      final cachedProfile = await preferences.getString(authorizationKey);
      if (cachedProfile == null) rethrow;
      authorizationData =
          Map<String, dynamic>.from(jsonDecode(cachedProfile) as Map);
    }
    if (authorizationData == null) {
      await FirebaseAuth.instance.signOut();
      throw StateError(
        'This account has not been authorized to access this database.',
      );
    }
    _authorization = AppAuthorization.fromMap(userId, authorizationData);
    if (_authorization!.role == AppRole.editor ||
        _authorization!.role == AppRole.viewer) {
      return _authorization!;
    }

    final key = '$_legacyImportKey$userId';
    if (await preferences.getBool(key) == true) return _authorization!;

    final legacyData = await LegacyDb.readExisting();
    if (legacyData == null) {
      await preferences.setBool(key, true);
      return _authorization!;
    }

    for (final entry in legacyData.entries) {
      final collection = _collection(entry.key);
      final cloudRecords = await collection.get(
        const GetOptions(source: Source.server),
      );
      final existingIds = cloudRecords.docs.map((doc) => doc.id).toSet();
      final missingRecords = entry.value
          .where((record) => !existingIds.contains(_documentId(record['id'])))
          .toList();

      for (var start = 0; start < missingRecords.length; start += 450) {
        final batch = _firestore.batch();
        for (final record in missingRecords.skip(start).take(450)) {
          final data = Map<String, dynamic>.from(record);
          final id = data['id'];
          batch.set(collection.doc(_documentId(id)), data);
        }
        await batch.commit();
      }
    }

    await preferences.setBool(key, true);
    return _authorization!;
  }

  static Future<List<Map<String, dynamic>>> all(
    String table, {
    String? orderBy,
  }) async {
    final snapshot = await _collection(table).get();
    return _decodeRecords(snapshot, orderBy: orderBy);
  }

  static Future<List<Map<String, dynamic>>> allFromDate(
    String table,
    String date,
  ) async {
    final snapshot = await _collection(table)
        .where('task_date', isGreaterThanOrEqualTo: date)
        .get();
    return _decodeRecords(snapshot);
  }

  static Future<List<Map<String, dynamic>>> forHistory(
    String table,
    int historyId,
  ) async {
    final snapshot = await _collection(table)
        .where('history_id', isEqualTo: historyId)
        .get();
    return _decodeRecords(snapshot);
  }

  static Future<Set<int>> _enabledViewerStaffIds() async {
    final snapshot = await _collection('authorized_users')
        .where('role', isEqualTo: 'viewer')
        .get(const GetOptions(source: Source.server));
    return enabledViewerStaffIds(
      snapshot.docs
          .map((document) => Map<String, Object?>.from(document.data())),
    );
  }

  static Future<Set<int>> _enabledViewerStaffIdsFor(
    Iterable<int> staffIds,
  ) async {
    final candidates = staffIds.toSet().toList();
    final profiles = <Map<String, Object?>>[];
    for (var start = 0; start < candidates.length; start += 30) {
      final staffIdBatch = candidates.skip(start).take(30).toList();
      final snapshot = await _collection('authorized_users')
          .where('staffId', whereIn: staffIdBatch)
          .get(const GetOptions(source: Source.server));
      profiles.addAll(
        snapshot.docs.map(
          (document) => Map<String, Object?>.from(document.data()),
        ),
      );
    }
    return enabledViewerStaffIds(profiles);
  }

  static Future<Map<String, dynamic>> getMyAssignments() async {
    final current = authorization;
    final staffId = current.staffId;
    if (current.role != AppRole.viewer || staffId == null) {
      throw StateError('This account is not a linked Viewer.');
    }

    final snapshot = await _collection('viewer_assignments')
        .where('staff_id', isEqualTo: staffId)
        .get();
    final assignments = _decodeRecords(snapshot, orderBy: 'task_date DESC')
        .where(viewerAssignmentHasOwnName)
        .toList();
    return {
      'assignments': assignments,
    };
  }

  static Future<String?> getViewerStaffName() async {
    final current = authorization;
    final staffId = current.staffId;
    if (current.role != AppRole.viewer || staffId == null) return null;

    final document = await _collection('staff').doc('$staffId').get();
    final name = (document.data()?['name'] ?? '').toString().trim();
    return name.isEmpty ? null : name;
  }

  static Stream<List<Map<String, dynamic>>> watchMyAssignments() async* {
    final current = authorization;
    final staffId = current.staffId;
    if (current.role != AppRole.viewer || staffId == null) {
      throw StateError('This account is not a linked Viewer.');
    }

    yield* _collection('viewer_assignments')
        .where('staff_id', isEqualTo: staffId)
        .snapshots()
        .map(
          (snapshot) => _decodeRecords(snapshot, orderBy: 'task_date DESC')
              .where(viewerAssignmentHasOwnName)
              .toList(),
        );
  }

  static Stream<List<Map<String, dynamic>>> watchAll(String table) =>
      _collection(table).snapshots().map(_decodeRecords);

  static List<Map<String, dynamic>> _decodeRecords(
    QuerySnapshot<Map<String, dynamic>> snapshot, {
    String? orderBy,
  }) {
    final records = snapshot.docs.map((document) {
      final data = document.data();
      data['id'] ??= int.tryParse(document.id) ?? document.id;
      return data;
    }).toList();
    final ordering = (orderBy ?? 'id')
        .split(',')
        .map((part) => part.trim().split(RegExp(r'\s+')))
        .toList();
    records.sort((a, b) {
      for (final part in ordering) {
        final field = part.first;
        final descending = part.length > 1 && part[1].toUpperCase() == 'DESC';
        final comparison = _compareValues(a[field], b[field]);
        if (comparison != 0) return descending ? -comparison : comparison;
      }
      return 0;
    });
    return records;
  }

  static int _compareValues(Object? left, Object? right) {
    if (left == null) return right == null ? 0 : 1;
    if (right == null) return -1;
    if (left is num && right is num) return left.compareTo(right);
    return left.toString().compareTo(right.toString());
  }

  static Future<Map<String, dynamic>?> get(String table, Object id) async {
    final document = await _collection(table).doc(_documentId(id)).get();
    if (!document.exists) return null;
    final data = document.data()!;
    data['id'] ??= int.tryParse(document.id) ?? document.id;
    return data;
  }

  static Future<int> insert(String table, Map<String, Object?> values) async {
    final id = _newId();
    _trackWrite(_collection(table).doc('$id').set({...values, 'id': id}));
    return id;
  }

  static Future<void> update(
    String table,
    int id,
    Map<String, Object?> values,
  ) async {
    _trackWrite(
      _collection(table).doc('$id').set(
        {...values, 'id': id},
        SetOptions(merge: true),
      ),
    );
  }

  static Future<void> updateMatching(
    String table,
    String field,
    Object? value,
    Map<String, Object?>? Function(Map<String, dynamic>) valuesForRecord,
  ) async {
    final snapshot =
        await _collection(table).where(field, isEqualTo: value).get();
    final operations = <void Function(WriteBatch)>[];
    for (final document in snapshot.docs) {
      final record = document.data();
      record['id'] ??= int.tryParse(document.id) ?? document.id;
      final values = valuesForRecord(record);
      if (values == null) continue;
      operations.add((batch) => batch.set(
            _collection(table).doc(document.id),
            {...values, 'id': record['id']},
            SetOptions(merge: true),
          ));
    }
    await _commitOperations(operations);
  }

  static Future<void> delete(String table, int id) async {
    _trackWrite(_collection(table).doc('$id').delete());
  }

  static Future<void> deleteMany(String table, Iterable<int> ids) async {
    final operations = ids
        .map<void Function(WriteBatch)>(
          (id) => (batch) => batch.delete(_collection(table).doc('$id')),
        )
        .toList();
    await _commitOperations(operations);
  }

  static Future<void> deleteHistory(int id) => deleteHistories([id]);

  static Future<void> deleteHistories(Iterable<int> ids) async {
    final historyIds = ids.toSet();
    if (historyIds.isEmpty) return;
    final operations = <void Function(WriteBatch)>[];
    for (final table in [
      'task_staff',
      'task_preachers',
      'task_precept_givers',
    ]) {
      final idsList = historyIds.toList();
      for (var start = 0; start < idsList.length; start += 30) {
        final historyIdBatch = idsList.skip(start).take(30).toList();
        final records = await _collection(table)
            .where('history_id', whereIn: historyIdBatch)
            .get();
        for (final record in records.docs) {
          operations.add((batch) => batch.delete(
                _collection(table).doc(record.id),
              ));
        }
      }
    }
    final viewerHistoryIds = historyIds.toList();
    for (var start = 0; start < viewerHistoryIds.length; start += 30) {
      final historyIdBatch = viewerHistoryIds.skip(start).take(30).toList();
      final viewerRecords = await _collection('viewer_assignments')
          .where('history_id', whereIn: historyIdBatch)
          .get();
      for (final record in viewerRecords.docs) {
        operations.add((batch) => batch.delete(record.reference));
      }
    }
    for (final id in historyIds) {
      operations.add(
        (batch) => batch.delete(_collection('task_history').doc('$id')),
      );
    }
    await _commitOperations(operations);
  }

  static Future<int> rebuildViewerAssignmentIndex() async {
    if (authorization.role != AppRole.owner &&
        authorization.role != AppRole.admin) {
      throw StateError('Only Owner or Admin can rebuild Viewer assignments.');
    }

    final viewerStaffIds = await _enabledViewerStaffIds();
    if (viewerStaffIds.isEmpty) return 0;

    final histories = <int, Map<String, Object?>>{};
    final participantsByTable = <String, Map<int, List<Map<String, Object?>>>>{
      'task_staff': {},
      'task_preachers': {},
      'task_precept_givers': {},
    };
    final viewerIds = viewerStaffIds.toList();
    for (final table in participantsByTable.keys) {
      for (var start = 0; start < viewerIds.length; start += 30) {
        final staffIdBatch = viewerIds.skip(start).take(30).toList();
        final snapshot = await _collection(table)
            .where('staff_id', whereIn: staffIdBatch)
            .get(const GetOptions(source: Source.server));
        for (final document in snapshot.docs) {
          final participant = Map<String, Object?>.from(document.data());
          final historyId = participant['history_id'];
          if (historyId is! int) {
            throw StateError(
              'An assignment participant has an invalid history ID.',
            );
          }
          participantsByTable[table]!
              .putIfAbsent(historyId, () => [])
              .add(participant);
        }
      }
    }

    final historyIds = participantsByTable.values
        .expand((byHistory) => byHistory.keys)
        .toSet()
        .toList();
    for (var start = 0; start < historyIds.length; start += 30) {
      final historyIdBatch = historyIds.skip(start).take(30).toList();
      final snapshot = await _collection('task_history')
          .where(
            FieldPath.documentId,
            whereIn: historyIdBatch.map((id) => '$id').toList(),
          )
          .get(const GetOptions(source: Source.server));
      for (final document in snapshot.docs) {
        final historyId = int.tryParse(document.id);
        if (historyId == null) {
          throw StateError('A task history document has an invalid ID.');
        }
        histories[historyId] = Map<String, Object?>.from(document.data());
      }
    }

    final desired = <String, Map<String, Object?>>{};
    for (final entry in histories.entries) {
      desired.addAll(
        buildViewerAssignmentRecords(
          historyId: entry.key,
          history: entry.value,
          staff: participantsByTable['task_staff']![entry.key] ?? const [],
          preachers:
              participantsByTable['task_preachers']![entry.key] ?? const [],
          preceptGivers:
              participantsByTable['task_precept_givers']![entry.key] ??
                  const [],
        ),
      );
    }

    final existingViewerDocuments =
        <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    for (var start = 0; start < viewerIds.length; start += 30) {
      final staffIdBatch = viewerIds.skip(start).take(30).toList();
      final snapshot = await _collection('viewer_assignments')
          .where('staff_id', whereIn: staffIdBatch)
          .get(const GetOptions(source: Source.server));
      existingViewerDocuments.addAll(snapshot.docs);
    }
    final operations = <void Function(WriteBatch)>[
      for (final document in existingViewerDocuments)
        if (!desired.containsKey(document.id))
          (batch) => batch.delete(document.reference),
      for (final entry in desired.entries)
        (batch) => batch.set(
              _collection('viewer_assignments').doc(entry.key),
              entry.value,
            ),
    ];
    for (var start = 0; start < operations.length; start += 450) {
      final batch = _firestore.batch();
      for (final operation in operations.skip(start).take(450)) {
        operation(batch);
      }
      await batch.commit();
    }
    return desired.length;
  }

  static Future<String> saveAssignment({
    required Map<String, Object?> history,
    required List<Map<String, Object?>> staff,
    required List<Map<String, Object?>> preachers,
    required List<Map<String, Object?>> preceptGivers,
    int? editingId,
    int? temporaryTemplateId,
  }) async {
    final historyIds = await saveAssignments(
      assignments: [
        AssignmentSaveData(
          history: history,
          staff: staff,
          preachers: preachers,
          preceptGivers: preceptGivers,
        ),
      ],
      editingId: editingId,
      temporaryTemplateId: temporaryTemplateId,
    );
    return historyIds.single;
  }

  static Future<List<String>> saveAssignments({
    required List<AssignmentSaveData> assignments,
    int? editingId,
    int? temporaryTemplateId,
  }) async {
    if (authorization.role != AppRole.owner &&
        authorization.role != AppRole.admin) {
      throw StateError('This role cannot create approved assignments.');
    }
    if (assignments.isEmpty) return const [];
    if (editingId != null && assignments.length != 1) {
      throw ArgumentError('An edited assignment must contain exactly one row.');
    }

    final childCollections = [
      'task_staff',
      'task_preachers',
      'task_precept_givers',
    ];
    final operations = <void Function(WriteBatch)>[];

    if (editingId != null) {
      for (final table in childCollections) {
        final children = await forHistory(table, editingId);
        for (final child in children) {
          operations.add((batch) => batch.delete(
                _collection(table).doc(_documentId(child['id'])),
              ));
        }
      }
    }

    final historyIds = <String>[];
    for (final assignment in assignments) {
      final historyId = editingId ?? _newId();
      historyIds.add(historyId.toString());
      final participantStaffIds = <int>{
        for (final person in [
          ...assignment.staff,
          ...assignment.preachers,
          ...assignment.preceptGivers,
        ])
          if (person['staff_id'] is int) person['staff_id'] as int,
      };
      final viewerStaffIds =
          await _enabledViewerStaffIdsFor(participantStaffIds);
      final viewerAssignments = buildViewerAssignmentRecords(
        historyId: historyId,
        history: assignment.history,
        staff: assignment.staff,
        preachers: assignment.preachers,
        preceptGivers: assignment.preceptGivers,
      )..removeWhere(
          (_, record) => !viewerStaffIds.contains(record['staff_id']),
        );
      if (editingId != null) {
        final existingViewerAssignments =
            await _collection('viewer_assignments')
                .where('history_id', isEqualTo: editingId)
                .get();
        for (final document in existingViewerAssignments.docs) {
          if (!viewerAssignments.containsKey(document.id)) {
            operations.add((batch) => batch.delete(document.reference));
          }
        }
      }

      operations.add((batch) => batch.set(
            _collection('task_history').doc('$historyId'),
            {...assignment.history, 'id': historyId},
          ));
      for (final entry in [
        ...assignment.staff.map((record) => ('task_staff', record)),
        ...assignment.preachers.map((record) => ('task_preachers', record)),
        ...assignment.preceptGivers
            .map((record) => ('task_precept_givers', record)),
      ]) {
        final id = _newId();
        operations.add((batch) => batch.set(
              _collection(entry.$1).doc('$id'),
              {...entry.$2, 'id': id, 'history_id': historyId},
            ));
      }
      for (final entry in viewerAssignments.entries) {
        operations.add((batch) => batch.set(
              _collection('viewer_assignments').doc(entry.key),
              entry.value,
            ));
      }
    }

    if (temporaryTemplateId != null) {
      final template =
          await _collection('templates').doc('$temporaryTemplateId').get();
      if (template.data()?['is_temporary'] == 1 &&
          template.data()?['archived'] != 1) {
        operations.add((batch) => batch.set(
              _collection('templates').doc('$temporaryTemplateId'),
              {'id': temporaryTemplateId, 'archived': 1},
              SetOptions(merge: true),
            ));
      }
    }

    await _commitOperations(operations, waitForCommit: true);
    return historyIds;
  }

  static Future<void> applyAnnualVassaUpdate({DateTime? now}) async {
    final todayValue = now ?? DateTime.now();
    final today = DateTime(todayValue.year, todayValue.month, todayValue.day);
    final metadataRef = _collection('app_meta').doc(_lastVassaUpdateKey);
    final metadata = await metadataRef.get();
    final lastProcessedYear =
        int.tryParse((metadata.data()?['value'] ?? '').toString());
    final firstYear =
        lastProcessedYear == null ? today.year : lastProcessedYear + 1;

    final staff = await all('staff');
    final recalculatedIds = <int>{};
    final updates = <int, int>{};
    for (final record in staff) {
      if (isVassaExcludedStatus(record['status'])) continue;
      final id = record['id'];
      if (id is! int) continue;

      if (isManualVassaCountMode(record['vassa_mode'])) {
        continue;
      }

      final updatedAge = completedVassaCount(
        ordinationDate: record['ordination_date'],
        throughDate: today,
      );
      if (updatedAge == null) continue;

      final currentAge = int.tryParse((record['age'] ?? '').toString()) ?? 0;
      if (currentAge != updatedAge) updates[id] = updatedAge;
      record['age'] = updatedAge;
      recalculatedIds.add(id);
    }

    int? processedYear;
    for (var year = firstYear; year <= today.year; year++) {
      final incrementDate = vassaIncrementDateForYear(year);
      final vassaStartDate = vassaStartDateForYear(year);
      if (incrementDate == null || vassaStartDate == null) break;
      if (today.isBefore(incrementDate)) break;

      for (final record in staff) {
        final id = record['id'];
        if (id is! int || recalculatedIds.contains(id)) continue;
        if (!shouldIncrementVassaForRecord(
          status: record['status'],
          vassaMode: record['vassa_mode'],
          ordinationDate: record['ordination_date'],
          vassaStartDate: vassaStartDate,
        )) {
          continue;
        }
        final currentAge = int.tryParse((record['age'] ?? '').toString()) ?? 0;
        final updatedAge = currentAge + 1;
        updates[id] = updatedAge;
        record['age'] = updatedAge;
      }
      processedYear = year;
    }

    final operations = <void Function(WriteBatch)>[];
    for (final entry in updates.entries) {
      operations.add((batch) => batch.set(
            _collection('staff').doc('${entry.key}'),
            {'id': entry.key, 'age': entry.value},
            SetOptions(merge: true),
          ));
    }
    if (processedYear != null) {
      operations.add((batch) => batch.set(
            metadataRef,
            {'key': _lastVassaUpdateKey, 'value': processedYear.toString()},
          ));
    }
    await _commitOperations(operations);
  }
}
