import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:global_study_platform/core/database/app_database.dart';
import 'package:global_study_platform/features/library/domain/study_resource.dart';
import 'package:global_study_platform/features/workspace/data/workspace_repository.dart';
import 'package:global_study_platform/features/workspace/domain/workspace_sync_status.dart';

void main() {
  late AppDatabase database;
  late WorkspaceRepository repository;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    repository = WorkspaceRepository(
      database: database,
      ownerId: 'student-a',
      autoSync: false,
    );
  });

  tearDown(() async {
    await repository.dispose();
    await database.close();
  });

  test('notes, bookmarks, highlights, and progress save offline', () async {
    await repository.saveNote(
      title: 'Cell structure',
      bodyMarkdown: '## Nucleus',
      tags: const ['biology', 'revision'],
    );
    final note = (await repository.watchNotes().first).single;
    expect(note.title, 'Cell structure');
    expect(jsonDecode(note.tagsJson), ['biology', 'revision']);

    await repository.saveNote(
      id: note.id,
      title: 'Cell structure revised',
      bodyMarkdown: 'Updated offline',
      tags: const ['biology'],
    );
    expect(
      (await repository.getNote(note.id))?.bodyMarkdown,
      'Updated offline',
    );
    await repository.deleteNote(note.id);
    expect(await repository.getNote(note.id), isNull);
    final deletedNote = await (database.select(
      database.localStudyNotes,
    )..where((row) => row.id.equals(note.id))).getSingle();
    expect(deletedNote.deletedAt, isNotNull);
    expect(await repository.watchNotes().first, isEmpty);

    await repository.toggleBookmark(resourceId: 'resource-1');
    final bookmark = (await repository.watchBookmarks().first).single;
    expect(bookmark.resourceId, 'resource-1');
    await repository.deleteBookmark(bookmark.id);
    expect(await repository.watchBookmarks().first, isEmpty);

    await repository.addHighlight(
      resourceId: 'resource-1',
      selectedText: 'Mitochondria',
      pageNumber: 4,
      annotationNote: 'Review energy production',
    );
    final highlight = (await repository.watchHighlights().first).single;
    expect(highlight.selectedText, 'Mitochondria');
    await repository.deleteHighlight(highlight.id);
    expect(await repository.watchHighlights().first, isEmpty);

    await repository.saveProgress(
      resourceId: 'resource-1',
      pageNumber: 5,
      position: 0.4,
    );
    final progress = (await repository.watchProgress().first).single;
    expect(progress.lastReadPage, 5);
    expect(progress.lastPosition, 0.4);

    final pending = await database.select(database.syncOutbox).get();
    expect(pending.length, 4);
    expect(pending.map((row) => row.idempotencyKey).toSet().length, 4);
    expect(repository.currentSyncStatus, WorkspaceSyncStatus.offline);
  });

  test(
    'saved resource metadata is available offline and can be removed',
    () async {
      const resource = StudyResource(
        id: 'public-resource',
        title: 'Offline study guide',
        description: 'Metadata cached locally',
        language: 'en',
        resourceType: 'document',
        downloadCount: 0,
      );

      await repository.toggleOfflineResource(resource);
      expect(
        (await repository.watchCachedResources().first).single.title,
        resource.title,
      );
      await repository.toggleOfflineResource(resource);
      expect(await repository.watchCachedResources().first, isEmpty);
    },
  );

  test(
    'folders support nesting and enqueue idempotent writes offline',
    () async {
      await repository.createFolder(name: 'Biology');
      final parent = (await repository.watchFolders().first).single;
      await repository.createFolder(
        name: 'Cell biology',
        parentFolderId: parent.id,
      );
      final folders = await repository.watchFolders().first;

      expect(folders, hasLength(2));
      expect(
        folders
            .singleWhere((folder) => folder.name == 'Cell biology')
            .parentFolderId,
        parent.id,
      );
      final queued = await database.select(database.syncOutbox).get();
      expect(queued, hasLength(2));
      expect(queued.every((row) => row.idempotencyKey.isNotEmpty), isTrue);
    },
  );

  test('pending outbox count is exposed to account controls', () async {
    await repository.saveNote(
      title: 'Pending note',
      bodyMarkdown: 'Waiting for sync',
    );

    expect(await repository.watchPendingOutboxCount().first, 1);
  });

  test('failed push increments retry count and can be retried', () async {
    final gateway = FakeWorkspaceSyncGateway()..failNextUpsert = true;
    final syncRepository = WorkspaceRepository(
      database: database,
      ownerId: 'student-a',
      gateway: gateway,
      autoSync: false,
    );
    addTearDown(syncRepository.dispose);

    await syncRepository.saveNote(
      title: 'Offline first',
      bodyMarkdown: 'draft',
    );
    await syncRepository.sync();
    var pending = await database.select(database.syncOutbox).getSingle();
    expect(pending.retryCount, 1);
    expect(pending.lastError, contains('temporary network failure'));

    await syncRepository.retryPendingNow();
    expect(await database.select(database.syncOutbox).get(), isEmpty);
    expect(syncRepository.currentSyncStatus, WorkspaceSyncStatus.synced);
    expect(gateway.rows['study_notes'], hasLength(1));
  });

  test(
    'legacy progress is updated by owner and resource instead of duplicated',
    () async {
      final gateway = FakeWorkspaceSyncGateway();
      gateway.rows['reading_progress'] = {
        'legacy-progress-id': {
          'id': 'legacy-progress-id',
          'owner_id': 'student-a',
          'resource_id': 'resource-legacy',
          'page_number': 1,
          'progress_fraction': 0,
          'last_position': null,
          'completion_status': 'in_progress',
          'last_opened_at': DateTime.now()
              .toUtc()
              .subtract(const Duration(days: 1))
              .toIso8601String(),
          'updated_at': DateTime.now()
              .toUtc()
              .subtract(const Duration(days: 1))
              .toIso8601String(),
          'deleted_at': null,
          'sync_version': 1,
        },
      };
      final syncRepository = WorkspaceRepository(
        database: database,
        ownerId: 'student-a',
        gateway: gateway,
        autoSync: false,
      );
      addTearDown(syncRepository.dispose);

      await syncRepository.saveProgress(
        resourceId: 'resource-legacy',
        pageNumber: 7,
      );
      await syncRepository.sync();

      final rows = gateway.rows['reading_progress']!;
      expect(rows, hasLength(1));
      expect(rows['legacy-progress-id']!['page_number'], 7);
      expect(await database.select(database.syncOutbox).get(), isEmpty);
    },
  );

  test(
    'newer server edit is captured without replacing the local note',
    () async {
      final gateway = FakeWorkspaceSyncGateway();
      final syncRepository = WorkspaceRepository(
        database: database,
        ownerId: 'student-a',
        gateway: gateway,
        autoSync: false,
      );
      addTearDown(syncRepository.dispose);
      const noteId = 'note-conflict';

      await syncRepository.saveNote(
        id: noteId,
        title: 'Local edit',
        bodyMarkdown: 'Keep my changes',
      );
      gateway.rows['study_notes'] = {
        noteId: {
          'id': noteId,
          'owner_id': 'student-a',
          'folder_id': null,
          'resource_id': null,
          'page_number': null,
          'title': 'Remote edit',
          'body_markdown': 'Newer server copy',
          'tags': <String>[],
          'is_pinned': false,
          'is_archived': false,
          'updated_at': DateTime.now()
              .toUtc()
              .add(const Duration(days: 1))
              .toIso8601String(),
          'deleted_at': null,
          'sync_version': 2,
        },
      };

      await syncRepository.sync();
      expect(
        (await syncRepository.getNote(noteId))?.bodyMarkdown,
        'Keep my changes',
      );
      final operation = await database.select(database.syncOutbox).getSingle();
      expect(operation.state, 'conflict');
      expect(operation.payloadJson, contains('Keep my changes'));
      final conflict = await database
          .select(database.syncConflicts)
          .getSingle();
      expect(syncRepository.currentSyncStatus, WorkspaceSyncStatus.error);

      await syncRepository.saveNote(
        id: noteId,
        title: 'Latest local edit',
        bodyMarkdown: 'Preserve this newer offline edit',
      );
      await syncRepository.resolveConflict(conflict.id, keepLocal: true);
      final queued = await database.select(database.syncOutbox).getSingle();
      final localPayload =
          jsonDecode(queued.payloadJson) as Map<String, dynamic>;
      expect(queued.state, 'pending');
      expect(localPayload['sync_version'], 3);
      expect(localPayload['body_markdown'], 'Preserve this newer offline edit');
      expect(await database.select(database.syncConflicts).get(), isEmpty);
    },
  );

  test('conflict can be resolved by accepting the server version', () async {
    final gateway = FakeWorkspaceSyncGateway();
    final syncRepository = WorkspaceRepository(
      database: database,
      ownerId: 'student-a',
      gateway: gateway,
      autoSync: false,
    );
    addTearDown(syncRepository.dispose);
    const noteId = 'note-remote-resolution';
    await syncRepository.saveNote(
      id: noteId,
      title: 'Local',
      bodyMarkdown: 'Local body',
    );
    gateway.rows['study_notes'] = {
      noteId: {
        'id': noteId,
        'owner_id': 'student-a',
        'folder_id': null,
        'resource_id': null,
        'page_number': null,
        'title': 'Remote',
        'body_markdown': 'Server body',
        'tags': <String>[],
        'is_pinned': false,
        'is_archived': false,
        'updated_at': DateTime.now()
            .toUtc()
            .add(const Duration(days: 1))
            .toIso8601String(),
        'deleted_at': null,
        'sync_version': 2,
      },
    };
    await syncRepository.sync();
    final conflict = await database.select(database.syncConflicts).getSingle();

    await syncRepository.resolveConflict(conflict.id, keepLocal: false);
    expect((await syncRepository.getNote(noteId))?.bodyMarkdown, 'Server body');
    expect(await database.select(database.syncOutbox).get(), isEmpty);
    expect(await database.select(database.syncConflicts).get(), isEmpty);
  });

  test('delta pull stores a server note in the local database', () async {
    final gateway = FakeWorkspaceSyncGateway();
    gateway.rows['study_notes'] = {
      'remote-note': {
        'id': 'remote-note',
        'owner_id': 'student-a',
        'folder_id': null,
        'resource_id': null,
        'page_number': null,
        'title': 'Pulled note',
        'body_markdown': 'Downloaded from cloud',
        'tags': <String>['sync'],
        'is_pinned': false,
        'is_archived': false,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
        'deleted_at': null,
        'sync_version': 1,
      },
    };
    final syncRepository = WorkspaceRepository(
      database: database,
      ownerId: 'student-a',
      gateway: gateway,
      autoSync: false,
    );
    addTearDown(syncRepository.dispose);

    await syncRepository.sync();
    expect((await syncRepository.getNote('remote-note'))?.title, 'Pulled note');
  });

  test(
    'delta pull pages through identical timestamps without skipping rows',
    () async {
      final gateway = FakeWorkspaceSyncGateway();
      final timestamp = DateTime.now().toUtc().toIso8601String();
      gateway.rows['study_notes'] = {
        for (var index = 0; index < 501; index++)
          'note-${index.toString().padLeft(3, '0')}': {
            'id': 'note-${index.toString().padLeft(3, '0')}',
            'owner_id': 'student-a',
            'folder_id': null,
            'resource_id': null,
            'page_number': null,
            'title': 'Note $index',
            'body_markdown': 'Body $index',
            'tags': <String>[],
            'is_pinned': false,
            'is_archived': false,
            'updated_at': timestamp,
            'deleted_at': null,
            'sync_version': 1,
          },
      };
      final syncRepository = WorkspaceRepository(
        database: database,
        ownerId: 'student-a',
        gateway: gateway,
        autoSync: false,
      );
      addTearDown(syncRepository.dispose);

      await syncRepository.sync();

      expect(
        await database.select(database.localStudyNotes).get(),
        hasLength(501),
      );
    },
  );
}

class FakeWorkspaceSyncGateway implements WorkspaceSyncGateway {
  final Map<String, Map<String, Map<String, dynamic>>> rows = {};
  bool failNextUpsert = false;

  @override
  Future<Map<String, dynamic>?> findOne(
    String table,
    String id, {
    String? ownerId,
    String? resourceId,
  }) async {
    if (table == 'reading_progress' && ownerId != null && resourceId != null) {
      final tableRows = rows[table];
      if (tableRows != null) {
        for (final row in tableRows.values) {
          if (row['owner_id'] == ownerId &&
              row['resource_id'] == resourceId) {
            return row;
          }
        }
      }
    }
    return rows[table]?[id];
  }

  @override
  Future<Map<String, dynamic>> upsert(
    String table,
    Map<String, dynamic> payload,
  ) async {
    if (failNextUpsert) {
      failNextUpsert = false;
      throw TimeoutException('temporary network failure');
    }
    final tableRows = rows.putIfAbsent(table, () => {});
    final existing = tableRows[payload['id'] as String];
    final acknowledged = {
      ...payload,
      'sync_version': ((existing?['sync_version'] as num?)?.toInt() ?? 0) + 1,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    tableRows[payload['id'] as String] = acknowledged;
    return acknowledged;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchChanges({
    required String table,
    required String ownerId,
    required DateTime updatedAfter,
    required String updatedAfterId,
    required int limit,
  }) async {
    final changes =
        rows[table]?.values.where((row) {
          if (row['owner_id'] != ownerId) return false;
          final updated = DateTime.parse(row['updated_at'] as String);
          final timestampOrder = updated.compareTo(updatedAfter);
          return timestampOrder > 0 ||
              (timestampOrder == 0 &&
                  (row['id'] as String).compareTo(updatedAfterId) > 0);
        }).toList() ??
        <Map<String, dynamic>>[];
    changes.sort((a, b) {
      final timestampOrder = DateTime.parse(a['updated_at'] as String)
          .compareTo(DateTime.parse(b['updated_at'] as String));
      return timestampOrder != 0
          ? timestampOrder
          : (a['id'] as String).compareTo(b['id'] as String);
    });
    return changes.take(limit).toList();
  }
}
