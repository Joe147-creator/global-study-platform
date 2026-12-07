import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

class CachedResources extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get language => text().withDefault(const Constant('en'))();
  TextColumn get visibility => text().withDefault(const Constant('public'))();
  IntColumn get syncVersion => integer().withDefault(const Constant(0))();
  DateTimeColumn get cachedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SyncOperationRow')
class SyncOperations extends Table {
  TextColumn get id => text()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  TextColumn get payloadJson => text()();
  IntColumn get baseSyncVersion => integer().withDefault(const Constant(0))();
  TextColumn get state => text().withDefault(const Constant('pending'))();
  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('DownloadedResourceRow')
class DownloadedResources extends Table {
  TextColumn get fileId => text()();
  TextColumn get resourceId => text()();
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get filePath => text()();
  TextColumn get fileFormat => text()();
  TextColumn get sha256Hash => text()();
  IntColumn get sizeBytes => integer()();
  DateTimeColumn get downloadedAt =>
      dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {fileId};
}

@TableIndex(
  name: 'local_study_folders_owner_updated_idx',
  columns: {#ownerId, #updatedAt},
)
class LocalStudyFolders extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get parentFolderId => text().nullable()();
  TextColumn get courseId => text().nullable()();
  TextColumn get subjectId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncVersion => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'local_study_notes_owner_updated_idx',
  columns: {#ownerId, #updatedAt},
)
@TableIndex(
  name: 'local_study_notes_owner_resource_idx',
  columns: {#ownerId, #resourceId},
)
class LocalStudyNotes extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get folderId => text().nullable()();
  TextColumn get resourceId => text().nullable()();
  IntColumn get pageNumber => integer().nullable()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get bodyMarkdown => text().withDefault(const Constant(''))();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncVersion => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'local_bookmarks_owner_updated_idx',
  columns: {#ownerId, #updatedAt},
)
@TableIndex(
  name: 'local_bookmarks_owner_resource_idx',
  columns: {#ownerId, #resourceId},
)
class LocalBookmarks extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get resourceId => text()();
  IntColumn get pageNumber => integer().nullable()();
  TextColumn get section => text().nullable()();
  IntColumn get positionOffset => integer().nullable()();
  TextColumn get label => text().withDefault(const Constant(''))();
  TextColumn get color => text().withDefault(const Constant('yellow'))();
  TextColumn get annotationNote => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncVersion => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'local_highlights_owner_updated_idx',
  columns: {#ownerId, #updatedAt},
)
@TableIndex(
  name: 'local_highlights_owner_resource_idx',
  columns: {#ownerId, #resourceId},
)
class LocalHighlights extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get resourceId => text()();
  IntColumn get pageNumber => integer().nullable()();
  TextColumn get section => text().nullable()();
  IntColumn get startOffset => integer().nullable()();
  IntColumn get endOffset => integer().nullable()();
  TextColumn get selectedText => text().withDefault(const Constant(''))();
  TextColumn get color => text().withDefault(const Constant('yellow'))();
  TextColumn get label => text().withDefault(const Constant(''))();
  TextColumn get annotationNote => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncVersion => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'local_study_progress_owner_updated_idx',
  columns: {#ownerId, #updatedAt},
)
@TableIndex(
  name: 'local_study_progress_owner_resource_idx',
  columns: {#ownerId, #resourceId},
)
class LocalStudyProgress extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get resourceId => text()();
  IntColumn get lastReadPage => integer().withDefault(const Constant(0))();
  RealColumn get lastPosition => real().nullable()();
  TextColumn get completionStatus =>
      text().withDefault(const Constant('not_started'))();
  DateTimeColumn get lastOpenedAt => dateTime().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  IntColumn get syncVersion => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'local_resource_reports_owner_state_idx',
  columns: {#userId, #state, #createdAt},
)
class LocalResourceReports extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();
  TextColumn get resourceId => text()();
  TextColumn get reason => text()();
  TextColumn get details => text().withDefault(const Constant(''))();
  TextColumn get state => text().withDefault(const Constant('pending'))();
  TextColumn get serverStatus => text().nullable()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get submittedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'sync_outbox_ready_idx',
  columns: {#state, #nextAttemptAt, #createdAt},
)
@DataClassName('SyncOutboxRow')
class SyncOutbox extends Table {
  TextColumn get id => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get operation => text()();
  TextColumn get payloadJson => text()();
  TextColumn get idempotencyKey => text().unique()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  TextColumn get state => text().withDefault(const Constant('pending'))();
  DateTimeColumn get nextAttemptAt =>
      dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@TableIndex(
  name: 'sync_conflicts_owner_entity_idx',
  columns: {#ownerId, #entityType, #entityId},
)
@DataClassName('SyncConflictRow')
class SyncConflicts extends Table {
  TextColumn get id => text()();
  TextColumn get ownerId => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get localPayloadJson => text()();
  TextColumn get remotePayloadJson => text()();
  DateTimeColumn get localUpdatedAt => dateTime()();
  DateTimeColumn get remoteUpdatedAt => dateTime()();
  DateTimeColumn get capturedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('SyncCursorRow')
class SyncCursors extends Table {
  TextColumn get ownerId => text()();
  TextColumn get entityType => text()();
  DateTimeColumn get lastUpdatedAt => dateTime()();
  TextColumn get lastId => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {ownerId, entityType};
}

@DriftDatabase(
  tables: [
    CachedResources,
    SyncOperations,
    DownloadedResources,
    LocalStudyFolders,
    LocalStudyNotes,
    LocalBookmarks,
    LocalHighlights,
    LocalStudyProgress,
    LocalResourceReports,
    SyncOutbox,
    SyncConflicts,
    SyncCursors,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => migrator.createAll(),
    onUpgrade: (migrator, from, to) async {
      if (from < 2) {
        await migrator.createTable(downloadedResources);
      }
      if (from < 3) {
        await migrator.createTable(localStudyFolders);
        await migrator.createTable(localStudyNotes);
        await migrator.createTable(localBookmarks);
        await migrator.createTable(localHighlights);
        await migrator.createTable(localStudyProgress);
        await migrator.createTable(syncOutbox);
        await migrator.createTable(syncConflicts);
        await migrator.createTable(syncCursors);
      }
      if (from < 4) {
        await migrator.createTable(localResourceReports);
      }
    },
  );

  static Future<AppDatabase> open() async {
    final directory = await getApplicationSupportDirectory();
    final file = File(p.join(directory.path, 'global_study.sqlite'));
    return AppDatabase(NativeDatabase.createInBackground(file));
  }
}
