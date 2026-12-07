import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:global_study_platform/app.dart';
import 'package:global_study_platform/core/config/app_config.dart';
import 'package:global_study_platform/core/database/app_database.dart';
import 'package:global_study_platform/core/router/app_router.dart';
import 'package:global_study_platform/features/downloads/application/download_service.dart';
import 'package:global_study_platform/features/workspace/application/workspace_providers.dart';
import 'package:global_study_platform/features/workspace/data/workspace_repository.dart';

void main() {
  testWidgets(
    'workspace tabs render in preview mode without backend credentials',
    skip: !AppConfig.isPreviewMode,
    (tester) async {
      final database = AppDatabase(NativeDatabase.memory());
      final repository = FakeWorkspaceRepository(database);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workspaceRepositoryProvider.overrideWith((ref) async => repository),
            downloadedResourcesProvider.overrideWith(
              (ref) => Stream.value(const <DownloadedResourceRow>[]),
            ),
          ],
          child: const GlobalStudyApp(),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(GlobalStudyApp)),
      );
      container.read(appRouterProvider).go('/my-library');
      await tester.pumpAndSettle();

      expect(find.text('Personal study workspace'), findsOneWidget);
      expect(find.text('Folders'), findsOneWidget);
      expect(find.text('Bookmarks & highlights'), findsOneWidget);
      expect(
        find.byTooltip('Offline; changes are saved on this device'),
        findsOneWidget,
      );
      await tester.tap(find.text('Notes').first);
      await tester.pumpAndSettle();
      expect(find.text('Your study notes will appear here.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await repository.dispose();
      await database.close();
    },
  );
}

class FakeWorkspaceRepository extends WorkspaceRepository {
  FakeWorkspaceRepository(AppDatabase database)
    : super(database: database, ownerId: 'preview-local-user', autoSync: false);

  @override
  Stream<List<CachedResource>> watchCachedResources() => Stream.value(const []);

  @override
  Stream<List<LocalStudyFolder>> watchFolders() => Stream.value(const []);

  @override
  Stream<List<LocalStudyNote>> watchNotes({bool includeArchived = false}) =>
      Stream.value(const []);

  @override
  Stream<List<LocalBookmark>> watchBookmarks({String? resourceId}) =>
      Stream.value(const []);

  @override
  Stream<List<LocalHighlight>> watchHighlights({String? resourceId}) =>
      Stream.value(const []);

  @override
  Stream<List<LocalStudyProgressData>> watchProgress() =>
      Stream.value(const []);

  @override
  Stream<List<SyncConflictRow>> watchConflicts() => Stream.value(const []);
}
