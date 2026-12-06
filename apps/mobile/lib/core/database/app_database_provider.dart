import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final database = await AppDatabase.open();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final syncQueueRepositoryProvider =
    Provider.family<SyncQueueRepository, AppDatabase>(
      (ref, database) => SyncQueueRepository(database),
    );

class SyncQueueRepository {
  const SyncQueueRepository(this._database);

  final AppDatabase _database;

  Future<int> enqueue(SyncOperationsCompanion operation) =>
      _database.into(_database.syncOperations).insert(operation);

  Stream<List<SyncOperationRow>> watchPending() {
    final query = _database.select(_database.syncOperations)
      ..where((operation) => operation.state.equals('pending'))
      ..orderBy([(operation) => OrderingTerm.asc(operation.createdAt)]);
    return query.watch();
  }
}
