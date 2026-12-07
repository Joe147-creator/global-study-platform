import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/database/app_database.dart';
import '../../library/domain/study_resource.dart';
import '../domain/workspace_sync_status.dart';

abstract interface class WorkspaceSyncGateway {
  Future<Map<String, dynamic>?> findOne(
    String table,
    String id, {
    String? ownerId,
    String? resourceId,
  });

  Future<Map<String, dynamic>> upsert(
    String table,
    Map<String, dynamic> payload,
  );

  Future<List<Map<String, dynamic>>> fetchChanges({
    required String table,
    required String ownerId,
    required DateTime updatedAfter,
    required String updatedAfterId,
    required int limit,
  });
}

class SupabaseWorkspaceSyncGateway implements WorkspaceSyncGateway {
  const SupabaseWorkspaceSyncGateway(this.client);

  final SupabaseClient client;

  @override
  Future<Map<String, dynamic>?> findOne(
    String table,
    String id, {
    String? ownerId,
    String? resourceId,
  }) {
    var query = client.from(table).select();
    if (table == 'reading_progress' &&
        ownerId != null &&
        resourceId != null) {
      query = query.eq('owner_id', ownerId).eq('resource_id', resourceId);
    } else {
      query = query.eq('id', id);
    }
    return query.maybeSingle();
  }

  @override
  Future<Map<String, dynamic>> upsert(
    String table,
    Map<String, dynamic> payload,
  ) async {
    return client
        .from(table)
        .upsert(payload, onConflict: 'id')
        .select()
        .single();
  }

  @override
  Future<List<Map<String, dynamic>>> fetchChanges({
    required String table,
    required String ownerId,
    required DateTime updatedAfter,
    required String updatedAfterId,
    required int limit,
  }) async {
    final filtered = client.from(table).select().eq('owner_id', ownerId);
    final timestamp = updatedAfter.toIso8601String();
    final query = updatedAfterId.isEmpty
        ? filtered.gt('updated_at', timestamp)
        : filtered.or(
            'updated_at.gt.$timestamp,and(updated_at.eq.$timestamp,id.gt.$updatedAfterId)',
          );
    final response = await query.order('updated_at').order('id').limit(limit);
    return (response as List).cast<Map<String, dynamic>>();
  }
}

class WorkspaceRepository {
  WorkspaceRepository({
    required this.database,
    required this.ownerId,
    this.gateway,
    this.autoSync = true,
  });

  final AppDatabase database;
  AppDatabase get _database => database;
  final String ownerId;
  final WorkspaceSyncGateway? gateway;
  final bool autoSync;
  final _statusChanges = StreamController<WorkspaceSyncStatus>.broadcast();
  WorkspaceSyncStatus _status = WorkspaceSyncStatus.offline;
  Timer? _retryTimer;
  int _deltaRetryCount = 0;
  bool _isSyncing = false;
  bool _disposed = false;

  WorkspaceSyncStatus get currentSyncStatus => _status;

  Stream<WorkspaceSyncStatus> get syncStatus async* {
    yield _status;
    yield* _statusChanges.stream;
  }

  Stream<List<LocalStudyFolder>> watchFolders() {
    final query = _database.select(_database.localStudyFolders)
      ..where(
        (folder) => folder.ownerId.equals(ownerId) & folder.deletedAt.isNull(),
      )
      ..orderBy([(folder) => OrderingTerm.asc(folder.name)]);
    return query.watch();
  }

  Stream<List<LocalStudyNote>> watchNotes({bool includeArchived = false}) {
    final query = _database.select(_database.localStudyNotes)
      ..where(
        (note) =>
            note.ownerId.equals(ownerId) &
            note.deletedAt.isNull() &
            (includeArchived
                ? const Constant(true)
                : note.isArchived.equals(false)),
      )
      ..orderBy([
        (note) => OrderingTerm.desc(note.isPinned),
        (note) => OrderingTerm.desc(note.updatedAt),
      ]);
    return query.watch();
  }

  Future<LocalStudyNote?> getNote(String id) =>
      (_database.select(_database.localStudyNotes)..where(
            (note) =>
                note.id.equals(id) &
                note.ownerId.equals(ownerId) &
                note.deletedAt.isNull(),
          ))
          .getSingleOrNull();

  Stream<List<LocalBookmark>> watchBookmarks({String? resourceId}) {
    final query = _database.select(_database.localBookmarks)
      ..where(
        (bookmark) =>
            bookmark.ownerId.equals(ownerId) &
            bookmark.deletedAt.isNull() &
            (resourceId == null
                ? const Constant(true)
                : bookmark.resourceId.equals(resourceId)),
      )
      ..orderBy([(bookmark) => OrderingTerm.desc(bookmark.updatedAt)]);
    return query.watch();
  }

  Stream<List<LocalHighlight>> watchHighlights({String? resourceId}) {
    final query = _database.select(_database.localHighlights)
      ..where(
        (highlight) =>
            highlight.ownerId.equals(ownerId) &
            highlight.deletedAt.isNull() &
            (resourceId == null
                ? const Constant(true)
                : highlight.resourceId.equals(resourceId)),
      )
      ..orderBy([(highlight) => OrderingTerm.desc(highlight.updatedAt)]);
    return query.watch();
  }

  Stream<List<LocalStudyProgressData>> watchProgress() {
    final query = _database.select(_database.localStudyProgress)
      ..where(
        (progress) =>
            progress.ownerId.equals(ownerId) & progress.deletedAt.isNull(),
      )
      ..orderBy([(progress) => OrderingTerm.desc(progress.lastOpenedAt)]);
    return query.watch();
  }

  Stream<List<CachedResource>> watchCachedResources() {
    final query = _database.select(_database.cachedResources)
      ..orderBy([(resource) => OrderingTerm.desc(resource.cachedAt)]);
    return query.watch();
  }

  Stream<int> watchPendingOutboxCount() {
    final query = _database.select(_database.syncOutbox)
      ..where((operation) => operation.state.equals('pending'));
    return query.watch().map((operations) => operations.length);
  }

  Stream<int> watchDownloadedFileCount() => _database
      .select(_database.downloadedResources)
      .watch()
      .map((resources) => resources.length);

  Stream<List<SyncConflictRow>> watchConflicts() {
    final query = _database.select(_database.syncConflicts)
      ..where((conflict) => conflict.ownerId.equals(ownerId))
      ..orderBy([(conflict) => OrderingTerm.desc(conflict.capturedAt)]);
    return query.watch();
  }

  Future<void> toggleOfflineResource(StudyResource resource) async {
    final existing = await (_database.select(
      _database.cachedResources,
    )..where((row) => row.id.equals(resource.id))).getSingleOrNull();
    if (existing != null) {
      await (_database.delete(
        _database.cachedResources,
      )..where((row) => row.id.equals(resource.id))).go();
      return;
    }
    await _database
        .into(_database.cachedResources)
        .insert(
          CachedResourcesCompanion.insert(
            id: resource.id,
            title: resource.title,
            description: Value(resource.description),
            language: Value(resource.language),
            visibility: const Value('public'),
          ),
        );
  }

  Future<void> createFolder({
    required String name,
    String description = '',
    String? parentFolderId,
    String? courseId,
    String? subjectId,
  }) async {
    final id = _newUuid();
    final now = DateTime.now().toUtc();
    final payload = <String, Object?>{
      'id': id,
      'owner_id': ownerId,
      'parent_folder_id': parentFolderId,
      'course_id': courseId,
      'subject_id': subjectId,
      'name': name.trim(),
      'description': description,
      'sync_version': 1,
      'updated_at': now.toIso8601String(),
      'deleted_at': null,
    };
    await _database.transaction(() async {
      await _database
          .into(_database.localStudyFolders)
          .insert(
            LocalStudyFoldersCompanion.insert(
              id: id,
              ownerId: ownerId,
              name: name.trim(),
              description: Value(description),
              parentFolderId: Value(parentFolderId),
              courseId: Value(courseId),
              subjectId: Value(subjectId),
              updatedAt: now,
              syncVersion: const Value(1),
            ),
          );
      await _enqueue('study_folders', id, 'insert', payload);
    });
    _scheduleSync();
  }

  Future<void> saveNote({
    String? id,
    required String title,
    required String bodyMarkdown,
    List<String> tags = const [],
    String? folderId,
    String? resourceId,
    int? pageNumber,
    bool isPinned = false,
    bool isArchived = false,
  }) async {
    final noteId = id ?? _newUuid();
    final existing =
        await (_database.select(_database.localStudyNotes)..where(
              (note) => note.id.equals(noteId) & note.ownerId.equals(ownerId),
            ))
            .getSingleOrNull();
    final now = DateTime.now().toUtc();
    final payload = <String, Object?>{
      'id': noteId,
      'owner_id': ownerId,
      'folder_id': folderId,
      'resource_id': resourceId,
      'page_number': pageNumber,
      'title': title,
      'body_markdown': bodyMarkdown,
      'tags': tags,
      'is_pinned': isPinned,
      'is_archived': isArchived,
      'sync_version': (existing?.syncVersion ?? 0) + 1,
      'updated_at': now.toIso8601String(),
      'deleted_at': null,
    };
    await _database.transaction(() async {
      await _database
          .into(_database.localStudyNotes)
          .insertOnConflictUpdate(
            LocalStudyNotesCompanion.insert(
              id: noteId,
              ownerId: ownerId,
              folderId: Value(folderId),
              resourceId: Value(resourceId),
              pageNumber: Value(pageNumber),
              title: Value(title),
              bodyMarkdown: Value(bodyMarkdown),
              tagsJson: Value(jsonEncode(tags)),
              isPinned: Value(isPinned),
              isArchived: Value(isArchived),
              updatedAt: now,
              syncVersion: Value((existing?.syncVersion ?? 0) + 1),
            ),
          );
      await _enqueue(
        'study_notes',
        noteId,
        existing == null ? 'insert' : 'update',
        payload,
      );
    });
    _scheduleSync();
  }

  Future<void> deleteNote(String id) async {
    final note = await getNote(id);
    if (note == null) return;
    final now = DateTime.now().toUtc();
    final deleted = note.copyWith(
      updatedAt: now,
      deletedAt: Value(now),
      syncVersion: note.syncVersion + 1,
    );
    await _database.transaction(() async {
      await _database
          .into(_database.localStudyNotes)
          .insertOnConflictUpdate(deleted.toCompanion(false));
      await _enqueue('study_notes', id, 'delete', _notePayload(deleted));
    });
    _scheduleSync();
  }

  Future<void> toggleBookmark({
    required String resourceId,
    int? pageNumber,
    String? section,
    int? positionOffset,
    String label = '',
    String color = 'yellow',
    String? annotationNote,
  }) async {
    final existing =
        await (_database.select(_database.localBookmarks)..where(
              (bookmark) =>
                  bookmark.ownerId.equals(ownerId) &
                  bookmark.resourceId.equals(resourceId) &
                  bookmark.pageNumber.equalsNullable(pageNumber) &
                  bookmark.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (existing != null && pageNumber == null && section == null) {
      await _deleteBookmark(existing);
      return;
    }

    final id = _newUuid();
    final now = DateTime.now().toUtc();
    final payload = <String, Object?>{
      'id': id,
      'owner_id': ownerId,
      'resource_id': resourceId,
      'page_number': pageNumber,
      'section': section,
      'position_offset': positionOffset,
      'label': label,
      'color': color,
      'annotation_note': annotationNote,
      'sync_version': 1,
      'updated_at': now.toIso8601String(),
      'deleted_at': null,
    };
    await _database.transaction(() async {
      await _database
          .into(_database.localBookmarks)
          .insert(
            LocalBookmarksCompanion.insert(
              id: id,
              ownerId: ownerId,
              resourceId: resourceId,
              pageNumber: Value(pageNumber),
              section: Value(section),
              positionOffset: Value(positionOffset),
              label: Value(label),
              color: Value(color),
              annotationNote: Value(annotationNote),
              updatedAt: now,
              syncVersion: const Value(1),
            ),
          );
      await _enqueue('bookmarks', id, 'insert', payload);
    });
    _scheduleSync();
  }

  Future<void> deleteBookmark(String id) async {
    final bookmark =
        await (_database.select(_database.localBookmarks)..where(
              (row) =>
                  row.id.equals(id) &
                  row.ownerId.equals(ownerId) &
                  row.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (bookmark != null) await _deleteBookmark(bookmark);
  }

  Future<void> _deleteBookmark(LocalBookmark bookmark) async {
    final now = DateTime.now().toUtc();
    final deleted = bookmark.copyWith(
      updatedAt: now,
      deletedAt: Value(now),
      syncVersion: bookmark.syncVersion + 1,
    );
    await _database.transaction(() async {
      await _database
          .into(_database.localBookmarks)
          .insertOnConflictUpdate(deleted.toCompanion(false));
      await _enqueue(
        'bookmarks',
        bookmark.id,
        'delete',
        _bookmarkPayload(deleted),
      );
    });
    _scheduleSync();
  }

  Future<void> addHighlight({
    required String resourceId,
    required String selectedText,
    int? pageNumber,
    String? section,
    int? startOffset,
    int? endOffset,
    String color = 'yellow',
    String label = '',
    String? annotationNote,
  }) async {
    final id = _newUuid();
    final now = DateTime.now().toUtc();
    final payload = <String, Object?>{
      'id': id,
      'owner_id': ownerId,
      'resource_id': resourceId,
      'page_number': pageNumber,
      'section': section,
      'start_offset': startOffset,
      'end_offset': endOffset,
      'selected_text': selectedText,
      'color': color,
      'label': label,
      'annotation_note': annotationNote,
      'sync_version': 1,
      'updated_at': now.toIso8601String(),
      'deleted_at': null,
    };
    await _database.transaction(() async {
      await _database
          .into(_database.localHighlights)
          .insert(
            LocalHighlightsCompanion.insert(
              id: id,
              ownerId: ownerId,
              resourceId: resourceId,
              pageNumber: Value(pageNumber),
              section: Value(section),
              startOffset: Value(startOffset),
              endOffset: Value(endOffset),
              selectedText: Value(selectedText),
              color: Value(color),
              label: Value(label),
              annotationNote: Value(annotationNote),
              updatedAt: now,
              syncVersion: const Value(1),
            ),
          );
      await _enqueue('highlights', id, 'insert', payload);
    });
    _scheduleSync();
  }

  Future<void> deleteHighlight(String id) async {
    final highlight =
        await (_database.select(_database.localHighlights)..where(
              (row) =>
                  row.id.equals(id) &
                  row.ownerId.equals(ownerId) &
                  row.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (highlight == null) return;
    final now = DateTime.now().toUtc();
    final deleted = highlight.copyWith(
      updatedAt: now,
      deletedAt: Value(now),
      syncVersion: highlight.syncVersion + 1,
    );
    await _database.transaction(() async {
      await _database
          .into(_database.localHighlights)
          .insertOnConflictUpdate(deleted.toCompanion(false));
      await _enqueue('highlights', id, 'delete', _highlightPayload(deleted));
    });
    _scheduleSync();
  }

  Future<void> saveProgress({
    required String resourceId,
    required int pageNumber,
    double? position,
    bool completed = false,
  }) async {
    final id = _stableProgressId(ownerId, resourceId);
    final existing =
        await (_database.select(_database.localStudyProgress)..where(
              (progress) =>
                  progress.id.equals(id) & progress.ownerId.equals(ownerId),
            ))
            .getSingleOrNull();
    final now = DateTime.now().toUtc();
    final payload = <String, Object?>{
      'id': id,
      'owner_id': ownerId,
      'resource_id': resourceId,
      'page_number': pageNumber,
      'progress_fraction': completed ? 1 : 0,
      'last_position': position,
      'completion_status': completed ? 'completed' : 'in_progress',
      'sync_version': (existing?.syncVersion ?? 0) + 1,
      'last_opened_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
      'deleted_at': null,
    };
    await _database.transaction(() async {
      await _database
          .into(_database.localStudyProgress)
          .insertOnConflictUpdate(
            LocalStudyProgressCompanion.insert(
              id: id,
              ownerId: ownerId,
              resourceId: resourceId,
              lastReadPage: Value(pageNumber),
              lastPosition: Value(position),
              completionStatus: Value(completed ? 'completed' : 'in_progress'),
              lastOpenedAt: Value(now),
              updatedAt: now,
              syncVersion: Value((existing?.syncVersion ?? 0) + 1),
            ),
          );
      await _enqueue(
        'reading_progress',
        id,
        existing == null ? 'insert' : 'update',
        payload,
      );
    });
    _scheduleSync();
  }

  Future<void> sync() async {
    if (_disposed || _isSyncing) return;
    final syncGateway = gateway;
    if (syncGateway == null) {
      _setStatus(WorkspaceSyncStatus.offline);
      return;
    }

    _isSyncing = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    _setStatus(WorkspaceSyncStatus.syncing);
    var pushFailed = false;
    try {
      while (!_disposed) {
        final pending =
            await (_database.select(_database.syncOutbox)
                  ..where((operation) => operation.state.equals('pending'))
                  ..orderBy([
                    (operation) => OrderingTerm.asc(operation.createdAt),
                  ]))
                .get();
        pending.sort(_compareOperations);
        final now = DateTime.now().toUtc();
        SyncOutboxRow? operation;
        for (final candidate in pending) {
          if (!candidate.nextAttemptAt.isAfter(now)) {
            operation = candidate;
            break;
          }
        }
        if (operation == null) break;

        try {
          await _push(syncGateway, operation);
        } on Object catch (error) {
          await _recordRetry(operation, error);
          pushFailed = true;
          _setStatus(
            error is TimeoutException
                ? WorkspaceSyncStatus.offline
                : WorkspaceSyncStatus.error,
          );
          break;
        }
      }

      await _pullDeltas(syncGateway);
      _deltaRetryCount = 0;
      final remaining = await (_database.select(
        _database.syncOutbox,
      )..where((operation) => operation.state.equals('pending'))).get();
      final conflicts = await (_database.select(
        _database.syncOutbox,
      )..where((operation) => operation.state.equals('conflict'))).get();
      if (conflicts.isNotEmpty) {
        _setStatus(WorkspaceSyncStatus.error);
      } else if (pushFailed) {
        return;
      } else if (remaining.isNotEmpty) {
        _setStatus(WorkspaceSyncStatus.pending);
        _scheduleRetry(remaining);
      } else {
        _setStatus(WorkspaceSyncStatus.synced);
      }
    } on Object catch (error) {
      _setStatus(
        error is TimeoutException
            ? WorkspaceSyncStatus.offline
            : WorkspaceSyncStatus.error,
      );
      _scheduleDeltaRetry();
    } finally {
      _isSyncing = false;
    }
  }

  int _compareOperations(SyncOutboxRow left, SyncOutboxRow right) {
    final createdOrder = left.createdAt.compareTo(right.createdAt);
    if (createdOrder != 0) return createdOrder;
    if (left.entityType == right.entityType &&
        left.entityId == right.entityId) {
      final leftVersion = _operationVersion(left);
      final rightVersion = _operationVersion(right);
      final versionOrder = leftVersion.compareTo(rightVersion);
      if (versionOrder != 0) return versionOrder;
    }
    return left.id.compareTo(right.id);
  }

  int _operationVersion(SyncOutboxRow operation) {
    final payload = jsonDecode(operation.payloadJson);
    if (payload is Map<String, dynamic>) {
      return _integer(payload['sync_version']);
    }
    return 0;
  }

  void _scheduleDeltaRetry() {
    if (_disposed || gateway == null) return;
    _deltaRetryCount++;
    final seconds = min(3600, 1 << min(_deltaRetryCount, 11));
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: seconds), () => unawaited(sync()));
  }

  Future<void> retryPendingNow() async {
    await (_database.update(
      _database.syncOutbox,
    )..where((operation) => operation.state.equals('pending'))).write(
      SyncOutboxCompanion(nextAttemptAt: Value(DateTime.now().toUtc())),
    );
    await sync();
  }

  Future<void> resolveConflict(
    String conflictId, {
    required bool keepLocal,
  }) async {
    final conflict =
        await (_database.select(_database.syncConflicts)..where(
              (row) => row.id.equals(conflictId) & row.ownerId.equals(ownerId),
            ))
            .getSingleOrNull();
    if (conflict == null) return;
    final operation =
        await (_database.select(_database.syncOutbox)..where(
              (row) =>
                  row.entityType.equals(conflict.entityType) &
                  row.entityId.equals(conflict.entityId) &
                  row.state.equals('conflict'),
            ))
            .getSingleOrNull();
    if (operation == null) {
      throw StateError('The conflicted local mutation is missing.');
    }

    final remote =
        jsonDecode(conflict.remotePayloadJson) as Map<String, dynamic>;
    await _database.transaction(() async {
      if (keepLocal) {
        final payload = await _bumpLocalVersion(
          conflict.entityType,
          conflict.entityId,
          _integer(remote['sync_version']) + 1,
        );
        await (_database.update(
          _database.syncOutbox,
        )..where((row) => row.id.equals(operation.id))).write(
          SyncOutboxCompanion(
            payloadJson: Value(jsonEncode(payload)),
            state: const Value('pending'),
            retryCount: const Value(0),
            lastError: const Value(null),
            nextAttemptAt: Value(DateTime.now().toUtc()),
          ),
        );
      } else {
        await _applyRemote(conflict.entityType, remote);
        await (_database.delete(
          _database.syncOutbox,
        )..where((row) => row.id.equals(operation.id))).go();
      }
      await (_database.delete(
        _database.syncConflicts,
      )..where((row) => row.id.equals(conflict.id))).go();
    });
    if (gateway != null && autoSync) {
      unawaited(sync());
    } else {
      final pending = await (_database.select(
        _database.syncOutbox,
      )..where((row) => row.state.equals('pending'))).get();
      final conflicts = await (_database.select(
        _database.syncOutbox,
      )..where((row) => row.state.equals('conflict'))).get();
      if (conflicts.isNotEmpty) {
        _setStatus(WorkspaceSyncStatus.error);
      } else if (pending.isNotEmpty) {
        _setStatus(WorkspaceSyncStatus.pending);
      } else {
        _setStatus(
          gateway == null
              ? WorkspaceSyncStatus.offline
              : WorkspaceSyncStatus.synced,
        );
      }
    }
  }

  Future<Map<String, Object?>> _bumpLocalVersion(
    String entityType,
    String entityId,
    int nextVersion,
  ) async {
    final now = DateTime.now().toUtc();
    switch (entityType) {
      case 'study_folders':
        final row =
            await (_database.select(_database.localStudyFolders)..where(
                  (item) =>
                      item.id.equals(entityId) & item.ownerId.equals(ownerId),
                ))
                .getSingleOrNull();
        if (row == null) throw StateError('The local folder is missing.');
        final updated = row.copyWith(updatedAt: now, syncVersion: nextVersion);
        await _database
            .into(_database.localStudyFolders)
            .insertOnConflictUpdate(updated.toCompanion(false));
        return _folderPayload(updated);
      case 'study_notes':
        final row =
            await (_database.select(_database.localStudyNotes)..where(
                  (item) =>
                      item.id.equals(entityId) & item.ownerId.equals(ownerId),
                ))
                .getSingleOrNull();
        if (row == null) throw StateError('The local note is missing.');
        final updated = row.copyWith(updatedAt: now, syncVersion: nextVersion);
        await _database
            .into(_database.localStudyNotes)
            .insertOnConflictUpdate(updated.toCompanion(false));
        return _notePayload(updated);
      case 'bookmarks':
        final row =
            await (_database.select(_database.localBookmarks)..where(
                  (item) =>
                      item.id.equals(entityId) & item.ownerId.equals(ownerId),
                ))
                .getSingleOrNull();
        if (row == null) throw StateError('The local bookmark is missing.');
        final updated = row.copyWith(updatedAt: now, syncVersion: nextVersion);
        await _database
            .into(_database.localBookmarks)
            .insertOnConflictUpdate(updated.toCompanion(false));
        return _bookmarkPayload(updated);
      case 'highlights':
        final row =
            await (_database.select(_database.localHighlights)..where(
                  (item) =>
                      item.id.equals(entityId) & item.ownerId.equals(ownerId),
                ))
                .getSingleOrNull();
        if (row == null) throw StateError('The local highlight is missing.');
        final updated = row.copyWith(updatedAt: now, syncVersion: nextVersion);
        await _database
            .into(_database.localHighlights)
            .insertOnConflictUpdate(updated.toCompanion(false));
        return _highlightPayload(updated);
      case 'reading_progress':
        final row =
            await (_database.select(_database.localStudyProgress)..where(
                  (item) =>
                      item.id.equals(entityId) & item.ownerId.equals(ownerId),
                ))
                .getSingleOrNull();
        if (row == null) throw StateError('The local progress is missing.');
        final updated = row.copyWith(updatedAt: now, syncVersion: nextVersion);
        await _database
            .into(_database.localStudyProgress)
            .insertOnConflictUpdate(updated.toCompanion(false));
        return _progressPayload(updated);
      default:
        throw ArgumentError.value(entityType, 'entityType');
    }
  }

  Future<void> _push(
    WorkspaceSyncGateway client,
    SyncOutboxRow operation,
  ) async {
    final payload = Map<String, dynamic>.from(
      jsonDecode(operation.payloadJson) as Map<String, dynamic>,
    );
    final table = _tableFor(operation.entityType);
    final remote = await client.findOne(
      table,
      operation.entityId,
      ownerId: ownerId,
      resourceId: payload['resource_id'] as String?,
    );
    if (remote != null) {
      if (_remoteMatchesLocal(operation.entityType, remote, payload)) {
        await _acknowledgeLocal(
          operation.entityType,
          operation.entityId,
          _integer(payload['sync_version']),
          remote,
        );
        await _removeOutbox(operation.id);
        return;
      }
      if (_remoteWins(remote, payload)) {
        await _captureConflict(operation, remote, payload);
        return;
      }
      if (operation.entityType == 'reading_progress') {
        payload['id'] = remote['id'];
      }
    }
    final acknowledged = await client.upsert(table, payload);
    await _acknowledgeLocal(
      operation.entityType,
      operation.entityId,
      _integer(payload['sync_version']),
      acknowledged,
    );
    await _removeOutbox(operation.id);
  }

  Future<void> _removeOutbox(String id) async {
    await (_database.delete(
      _database.syncOutbox,
    )..where((row) => row.id.equals(id))).go();
  }

  bool _remoteWins(Map<String, dynamic> remote, Map<String, dynamic> local) {
    final remoteVersion = _integer(remote['sync_version']);
    final localVersion = _integer(local['sync_version']);
    if (remoteVersion > 0 && localVersion > 0) {
      return remoteVersion > localVersion ||
          (remoteVersion == localVersion &&
              _date(remote['updated_at']).isAfter(_date(local['updated_at'])));
    }
    return _date(remote['updated_at']).isAfter(_date(local['updated_at']));
  }

  bool _remoteMatchesLocal(
    String entityType,
    Map<String, dynamic> remote,
    Map<String, dynamic> local,
  ) {
    final fields = switch (entityType) {
      'study_folders' => const [
        'parent_folder_id',
        'course_id',
        'subject_id',
        'name',
        'description',
        'deleted_at',
      ],
      'study_notes' => const [
        'folder_id',
        'resource_id',
        'page_number',
        'title',
        'body_markdown',
        'tags',
        'is_pinned',
        'is_archived',
        'deleted_at',
      ],
      'bookmarks' => const [
        'resource_id',
        'page_number',
        'section',
        'position_offset',
        'label',
        'color',
        'annotation_note',
        'deleted_at',
      ],
      'highlights' => const [
        'resource_id',
        'page_number',
        'section',
        'start_offset',
        'end_offset',
        'selected_text',
        'color',
        'label',
        'annotation_note',
        'deleted_at',
      ],
      'reading_progress' => const [
        'resource_id',
        'page_number',
        'last_position',
        'completion_status',
        'deleted_at',
      ],
      _ => throw ArgumentError.value(entityType, 'entityType'),
    };
    for (final field in fields) {
      final remoteValue = remote[field];
      final localValue = local[field];
      if (field == 'tags') {
        if (jsonEncode(remoteValue) != jsonEncode(localValue)) return false;
      } else if (field == 'deleted_at') {
        if ((remoteValue == null) != (localValue == null)) return false;
      } else if (remoteValue != localValue) {
        return false;
      }
    }
    return true;
  }

  Future<void> _acknowledgeLocal(
    String entityType,
    String entityId,
    int expectedVersion,
    Map<String, dynamic> remote,
  ) async {
    final remoteUpdated = _date(remote['updated_at']);
    final remoteVersion = _integer(remote['sync_version']);
    await _database.transaction(() async {
      switch (entityType) {
        case 'study_folders':
          final row =
              await (_database.select(_database.localStudyFolders)..where(
                    (entry) =>
                        entry.id.equals(entityId) &
                        entry.ownerId.equals(ownerId),
                  ))
                  .getSingleOrNull();
          if (row != null && row.syncVersion == expectedVersion) {
            await _database
                .into(_database.localStudyFolders)
                .insertOnConflictUpdate(
                  row
                      .copyWith(
                        updatedAt: remoteUpdated,
                        syncVersion: remoteVersion,
                      )
                      .toCompanion(false),
                );
          }
        case 'study_notes':
          final row =
              await (_database.select(_database.localStudyNotes)..where(
                    (entry) =>
                        entry.id.equals(entityId) &
                        entry.ownerId.equals(ownerId),
                  ))
                  .getSingleOrNull();
          if (row != null && row.syncVersion == expectedVersion) {
            await _database
                .into(_database.localStudyNotes)
                .insertOnConflictUpdate(
                  row
                      .copyWith(
                        updatedAt: remoteUpdated,
                        syncVersion: remoteVersion,
                      )
                      .toCompanion(false),
                );
          }
        case 'bookmarks':
          final row =
              await (_database.select(_database.localBookmarks)..where(
                    (entry) =>
                        entry.id.equals(entityId) &
                        entry.ownerId.equals(ownerId),
                  ))
                  .getSingleOrNull();
          if (row != null && row.syncVersion == expectedVersion) {
            await _database
                .into(_database.localBookmarks)
                .insertOnConflictUpdate(
                  row
                      .copyWith(
                        updatedAt: remoteUpdated,
                        syncVersion: remoteVersion,
                      )
                      .toCompanion(false),
                );
          }
        case 'highlights':
          final row =
              await (_database.select(_database.localHighlights)..where(
                    (entry) =>
                        entry.id.equals(entityId) &
                        entry.ownerId.equals(ownerId),
                  ))
                  .getSingleOrNull();
          if (row != null && row.syncVersion == expectedVersion) {
            await _database
                .into(_database.localHighlights)
                .insertOnConflictUpdate(
                  row
                      .copyWith(
                        updatedAt: remoteUpdated,
                        syncVersion: remoteVersion,
                      )
                      .toCompanion(false),
                );
          }
        case 'reading_progress':
          final row =
              await (_database.select(_database.localStudyProgress)..where(
                    (entry) =>
                        entry.id.equals(entityId) &
                        entry.ownerId.equals(ownerId),
                  ))
                  .getSingleOrNull();
          if (row != null && row.syncVersion == expectedVersion) {
            await _database
                .into(_database.localStudyProgress)
                .insertOnConflictUpdate(
                  row
                      .copyWith(
                        updatedAt: remoteUpdated,
                        syncVersion: remoteVersion,
                      )
                      .toCompanion(false),
                );
          }
      }
    });
  }

  Future<void> _captureConflict(
    SyncOutboxRow operation,
    Map<String, dynamic> remote,
    Map<String, dynamic> local,
  ) async {
    final remoteUpdated = _date(remote['updated_at']);
    final localUpdated = _date(local['updated_at']);
    await _database.transaction(() async {
      await _database
          .into(_database.syncConflicts)
          .insert(
            SyncConflictsCompanion.insert(
              id: _newUuid(),
              ownerId: ownerId,
              entityType: operation.entityType,
              entityId: operation.entityId,
              localPayloadJson: operation.payloadJson,
              remotePayloadJson: jsonEncode(remote),
              localUpdatedAt: localUpdated,
              remoteUpdatedAt: remoteUpdated,
            ),
          );
      await (_database.update(
        _database.syncOutbox,
      )..where((row) => row.id.equals(operation.id))).write(
        SyncOutboxCompanion(
          state: const Value('conflict'),
          lastError: const Value(
            'A newer server edit exists. Your local version was preserved.',
          ),
        ),
      );
    });
  }

  Future<void> _recordRetry(SyncOutboxRow operation, Object error) async {
    final retries = operation.retryCount + 1;
    final seconds = min(3600, 1 << min(retries, 11));
    final message = error.toString();
    final clippedMessage = message.length > 500
        ? message.substring(0, 500)
        : message;
    await (_database.update(
      _database.syncOutbox,
    )..where((row) => row.id.equals(operation.id))).write(
      SyncOutboxCompanion(
        retryCount: Value(retries),
        lastError: Value(clippedMessage),
        nextAttemptAt: Value(
          DateTime.now().toUtc().add(Duration(seconds: seconds)),
        ),
      ),
    );
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(seconds: seconds), () => unawaited(sync()));
  }

  void _scheduleRetry(List<SyncOutboxRow> operations) {
    if (_disposed || operations.isEmpty || gateway == null) return;
    _retryTimer?.cancel();
    final nextAttempt = operations
        .map((operation) => operation.nextAttemptAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
    final delay = nextAttempt.difference(DateTime.now().toUtc());
    _retryTimer = Timer(
      delay.isNegative ? Duration.zero : delay,
      () => unawaited(sync()),
    );
  }

  Future<void> _pullDeltas(WorkspaceSyncGateway client) async {
    for (final entityType in const [
      'study_folders',
      'study_notes',
      'bookmarks',
      'highlights',
      'reading_progress',
    ]) {
      final cursorRow =
          await (_database.select(_database.syncCursors)..where(
                (row) =>
                    row.ownerId.equals(ownerId) &
                    row.entityType.equals(entityType),
              ))
              .getSingleOrNull();
      var cursor = cursorRow?.lastUpdatedAt ?? DateTime.utc(1970);
      var cursorId = cursorRow?.lastId ?? '';
      while (!_disposed) {
        final rows = await client.fetchChanges(
          table: entityType,
          ownerId: ownerId,
          updatedAfter: cursor,
          updatedAfterId: cursorId,
          limit: 500,
        );
        if (rows.isEmpty) break;

        for (final remote in rows) {
          final remoteUpdated = _date(remote['updated_at']);
          final localUpdated = await _localUpdatedAt(
            entityType,
            remote['id'] as String,
          );
          final localVersion = await _localSyncVersion(
            entityType,
            remote['id'] as String,
          );
          final pending =
              await (_database.select(_database.syncOutbox)..where(
                    (row) =>
                        row.entityType.equals(entityType) &
                        row.entityId.equals(remote['id'] as String) &
                        row.state.isIn(['pending', 'conflict']),
                  ))
                  .getSingleOrNull();
          if (pending != null) {
            if (pending.state == 'pending') {
              final localPayload = Map<String, dynamic>.from(
                jsonDecode(pending.payloadJson) as Map<String, dynamic>,
              );
              if (_remoteWins(remote, localPayload)) {
                await _captureConflict(pending, remote, localPayload);
              }
            }
          } else if (localUpdated == null ||
              _remoteWins(remote, {
                'updated_at': localUpdated.toIso8601String(),
                'sync_version': localVersion,
              })) {
            await _applyRemote(entityType, remote);
          }
          cursor = remoteUpdated;
          cursorId = remote['id'] as String;
        }
        if (rows.length < 500) break;
      }

      await _database
          .into(_database.syncCursors)
          .insertOnConflictUpdate(
            SyncCursorsCompanion.insert(
              ownerId: ownerId,
              entityType: entityType,
              lastUpdatedAt: cursor,
              lastId: Value(cursorId),
            ),
          );
    }
  }

  Future<DateTime?> _localUpdatedAt(String entityType, String id) async {
    switch (entityType) {
      case 'study_folders':
        return (_database.select(_database.localStudyFolders)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.updatedAt)
            .getSingleOrNull();
      case 'study_notes':
        return (_database.select(_database.localStudyNotes)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.updatedAt)
            .getSingleOrNull();
      case 'bookmarks':
        return (_database.select(_database.localBookmarks)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.updatedAt)
            .getSingleOrNull();
      case 'highlights':
        return (_database.select(_database.localHighlights)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.updatedAt)
            .getSingleOrNull();
      case 'reading_progress':
        return (_database.select(_database.localStudyProgress)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.updatedAt)
            .getSingleOrNull();
      default:
        throw ArgumentError.value(entityType, 'entityType');
    }
  }

  Future<int?> _localSyncVersion(String entityType, String id) async {
    switch (entityType) {
      case 'study_folders':
        return (_database.select(_database.localStudyFolders)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.syncVersion)
            .getSingleOrNull();
      case 'study_notes':
        return (_database.select(_database.localStudyNotes)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.syncVersion)
            .getSingleOrNull();
      case 'bookmarks':
        return (_database.select(_database.localBookmarks)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.syncVersion)
            .getSingleOrNull();
      case 'highlights':
        return (_database.select(_database.localHighlights)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.syncVersion)
            .getSingleOrNull();
      case 'reading_progress':
        return (_database.select(_database.localStudyProgress)
              ..where((row) => row.id.equals(id) & row.ownerId.equals(ownerId)))
            .map((row) => row.syncVersion)
            .getSingleOrNull();
      default:
        throw ArgumentError.value(entityType, 'entityType');
    }
  }

  Future<void> _applyRemote(
    String entityType,
    Map<String, dynamic> remote,
  ) async {
    final updatedAt = _date(remote['updated_at']);
    final deletedAt = _nullableDate(remote['deleted_at']);
    switch (entityType) {
      case 'study_folders':
        await _database
            .into(_database.localStudyFolders)
            .insertOnConflictUpdate(
              LocalStudyFoldersCompanion.insert(
                id: remote['id'] as String,
                ownerId: ownerId,
                name: _string(remote['name']),
                description: Value(_string(remote['description'])),
                parentFolderId: Value(remote['parent_folder_id'] as String?),
                courseId: Value(remote['course_id'] as String?),
                subjectId: Value(remote['subject_id'] as String?),
                updatedAt: updatedAt,
                deletedAt: Value(deletedAt),
                syncVersion: Value(_integer(remote['sync_version'])),
              ),
            );
      case 'study_notes':
        final tags = (remote['tags'] as List?)?.cast<String>() ?? const [];
        await _database
            .into(_database.localStudyNotes)
            .insertOnConflictUpdate(
              LocalStudyNotesCompanion.insert(
                id: remote['id'] as String,
                ownerId: ownerId,
                folderId: Value(remote['folder_id'] as String?),
                resourceId: Value(remote['resource_id'] as String?),
                pageNumber: Value(_nullableInteger(remote['page_number'])),
                title: Value(_string(remote['title'])),
                bodyMarkdown: Value(_string(remote['body_markdown'])),
                tagsJson: Value(jsonEncode(tags)),
                isPinned: Value(remote['is_pinned'] as bool? ?? false),
                isArchived: Value(remote['is_archived'] as bool? ?? false),
                updatedAt: updatedAt,
                deletedAt: Value(deletedAt),
                syncVersion: Value(_integer(remote['sync_version'])),
              ),
            );
      case 'bookmarks':
        await _database
            .into(_database.localBookmarks)
            .insertOnConflictUpdate(
              LocalBookmarksCompanion.insert(
                id: remote['id'] as String,
                ownerId: ownerId,
                resourceId: remote['resource_id'] as String,
                pageNumber: Value(_nullableInteger(remote['page_number'])),
                section: Value(remote['section'] as String?),
                positionOffset: Value(
                  _nullableInteger(remote['position_offset']),
                ),
                label: Value(_string(remote['label'])),
                color: Value(_string(remote['color'], fallback: 'yellow')),
                annotationNote: Value(remote['annotation_note'] as String?),
                updatedAt: updatedAt,
                deletedAt: Value(deletedAt),
                syncVersion: Value(_integer(remote['sync_version'])),
              ),
            );
      case 'highlights':
        await _database
            .into(_database.localHighlights)
            .insertOnConflictUpdate(
              LocalHighlightsCompanion.insert(
                id: remote['id'] as String,
                ownerId: ownerId,
                resourceId: remote['resource_id'] as String,
                pageNumber: Value(_nullableInteger(remote['page_number'])),
                section: Value(remote['section'] as String?),
                startOffset: Value(_nullableInteger(remote['start_offset'])),
                endOffset: Value(_nullableInteger(remote['end_offset'])),
                selectedText: Value(_string(remote['selected_text'])),
                color: Value(_string(remote['color'], fallback: 'yellow')),
                label: Value(_string(remote['label'])),
                annotationNote: Value(remote['annotation_note'] as String?),
                updatedAt: updatedAt,
                deletedAt: Value(deletedAt),
                syncVersion: Value(_integer(remote['sync_version'])),
              ),
            );
      case 'reading_progress':
        await _database
            .into(_database.localStudyProgress)
            .insertOnConflictUpdate(
              LocalStudyProgressCompanion.insert(
                id: remote['id'] as String,
                ownerId: ownerId,
                resourceId: remote['resource_id'] as String,
                lastReadPage: Value(_integer(remote['page_number'])),
                lastPosition: Value(_nullableDouble(remote['last_position'])),
                completionStatus: Value(
                  _string(remote['completion_status'], fallback: 'not_started'),
                ),
                lastOpenedAt: Value(_nullableDate(remote['last_opened_at'])),
                updatedAt: updatedAt,
                deletedAt: Value(deletedAt),
                syncVersion: Value(_integer(remote['sync_version'])),
              ),
            );
      default:
        throw ArgumentError.value(entityType, 'entityType');
    }
  }

  Future<void> _enqueue(
    String entityType,
    String entityId,
    String operation,
    Map<String, Object?> payload,
  ) async {
    final now = DateTime.now().toUtc();
    final existingConflict =
        await (_database.select(_database.syncOutbox)..where(
              (row) =>
                  row.entityType.equals(entityType) &
                  row.entityId.equals(entityId) &
                  row.state.equals('conflict'),
            ))
            .getSingleOrNull();
    if (existingConflict != null) {
      await (_database.update(
        _database.syncOutbox,
      )..where((row) => row.id.equals(existingConflict.id))).write(
        SyncOutboxCompanion(
          operation: Value(operation),
          payloadJson: Value(jsonEncode(payload)),
        ),
      );
      await (_database.update(_database.syncConflicts)..where(
            (row) =>
                row.ownerId.equals(ownerId) &
                row.entityType.equals(entityType) &
                row.entityId.equals(entityId),
          ))
          .write(
            SyncConflictsCompanion(
              localPayloadJson: Value(jsonEncode(payload)),
              localUpdatedAt: Value(_date(payload['updated_at'])),
            ),
          );
      _setStatus(WorkspaceSyncStatus.error);
      return;
    }

    await (_database.delete(_database.syncOutbox)..where(
          (row) =>
              row.entityType.equals(entityType) &
              row.entityId.equals(entityId) &
              row.state.equals('pending'),
        ))
        .go();
    await _database
        .into(_database.syncOutbox)
        .insert(
          SyncOutboxCompanion.insert(
            id: _newUuid(),
            entityType: entityType,
            entityId: entityId,
            operation: operation,
            payloadJson: jsonEncode(payload),
            idempotencyKey: _newUuid(),
            nextAttemptAt: Value(now),
            createdAt: Value(now),
          ),
        );
    _setStatus(WorkspaceSyncStatus.pending);
  }

  Map<String, Object?> _notePayload(LocalStudyNote row) => {
    'id': row.id,
    'owner_id': ownerId,
    'folder_id': row.folderId,
    'resource_id': row.resourceId,
    'page_number': row.pageNumber,
    'title': row.title,
    'body_markdown': row.bodyMarkdown,
    'tags': jsonDecode(row.tagsJson),
    'is_pinned': row.isPinned,
    'is_archived': row.isArchived,
    'sync_version': row.syncVersion,
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
  };

  Map<String, Object?> _folderPayload(LocalStudyFolder row) => {
    'id': row.id,
    'owner_id': ownerId,
    'parent_folder_id': row.parentFolderId,
    'course_id': row.courseId,
    'subject_id': row.subjectId,
    'name': row.name,
    'description': row.description,
    'sync_version': row.syncVersion,
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
  };

  Map<String, Object?> _progressPayload(LocalStudyProgressData row) => {
    'id': row.id,
    'owner_id': ownerId,
    'resource_id': row.resourceId,
    'page_number': row.lastReadPage,
    'progress_fraction': row.completionStatus == 'completed' ? 1 : 0,
    'last_position': row.lastPosition,
    'completion_status': row.completionStatus,
    'last_opened_at': row.lastOpenedAt?.toUtc().toIso8601String(),
    'sync_version': row.syncVersion,
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
  };

  Map<String, Object?> _bookmarkPayload(LocalBookmark row) => {
    'id': row.id,
    'owner_id': ownerId,
    'resource_id': row.resourceId,
    'page_number': row.pageNumber,
    'section': row.section,
    'position_offset': row.positionOffset,
    'label': row.label,
    'color': row.color,
    'annotation_note': row.annotationNote,
    'sync_version': row.syncVersion,
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
  };

  Map<String, Object?> _highlightPayload(LocalHighlight row) => {
    'id': row.id,
    'owner_id': ownerId,
    'resource_id': row.resourceId,
    'page_number': row.pageNumber,
    'section': row.section,
    'start_offset': row.startOffset,
    'end_offset': row.endOffset,
    'selected_text': row.selectedText,
    'color': row.color,
    'label': row.label,
    'annotation_note': row.annotationNote,
    'sync_version': row.syncVersion,
    'updated_at': row.updatedAt.toUtc().toIso8601String(),
    'deleted_at': row.deletedAt?.toUtc().toIso8601String(),
  };

  void _scheduleSync() {
    if (gateway == null || _disposed) {
      _setStatus(WorkspaceSyncStatus.offline);
      return;
    }
    if (!autoSync) {
      _setStatus(WorkspaceSyncStatus.pending);
      return;
    }
    if (_disposed) {
      _setStatus(WorkspaceSyncStatus.offline);
      return;
    }
    scheduleMicrotask(() => unawaited(sync()));
  }

  void _setStatus(WorkspaceSyncStatus status) {
    if (_disposed || status == _status) return;
    _status = status;
    _statusChanges.add(status);
  }

  String _tableFor(String entityType) {
    const tables = {
      'study_folders',
      'study_notes',
      'bookmarks',
      'highlights',
      'reading_progress',
    };
    if (!tables.contains(entityType)) {
      throw ArgumentError.value(entityType, 'entityType');
    }
    return entityType;
  }

  static DateTime _date(Object? value) =>
      DateTime.parse(value! as String).toUtc();

  static DateTime? _nullableDate(Object? value) =>
      value == null ? null : _date(value);

  static String _string(Object? value, {String fallback = ''}) =>
      value is String ? value : fallback;

  static int _integer(Object? value) => (value as num?)?.toInt() ?? 0;

  static int? _nullableInteger(Object? value) => (value as num?)?.toInt();

  static double? _nullableDouble(Object? value) => (value as num?)?.toDouble();

  static String _newUuid() {
    final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0'));
    final value = hex.join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-'
        '${value.substring(20)}';
  }

  static String _stableProgressId(String ownerId, String resourceId) {
    final bytes = sha256.convert(utf8.encode('$ownerId:$resourceId')).bytes;
    final idBytes = bytes.take(16).toList();
    idBytes[6] = (idBytes[6] & 0x0f) | 0x50;
    idBytes[8] = (idBytes[8] & 0x3f) | 0x80;
    final hex = idBytes.map((byte) => byte.toRadixString(16).padLeft(2, '0'));
    final value = hex.join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-'
        '${value.substring(20)}';
  }

  Future<void> dispose() async {
    _disposed = true;
    _retryTimer?.cancel();
    await _statusChanges.close();
  }
}
