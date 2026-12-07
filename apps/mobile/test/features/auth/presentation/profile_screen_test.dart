import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:global_study_platform/app.dart';
import 'package:global_study_platform/core/config/app_config.dart';
import 'package:global_study_platform/core/database/app_database.dart';
import 'package:global_study_platform/core/router/app_router.dart';
import 'package:global_study_platform/features/moderation/application/resource_report_providers.dart';
import 'package:global_study_platform/features/moderation/data/resource_report_repository.dart';
import 'package:global_study_platform/features/workspace/application/workspace_providers.dart';
import 'package:global_study_platform/features/workspace/data/workspace_repository.dart';

void main() {
  testWidgets(
    'profile shows preview state and disables backend sync actions',
    skip: !AppConfig.isPreviewMode,
    (tester) async {
      final database = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      final workspace = FakeAccountWorkspaceRepository(database);
      final reports = ResourceReportRepository(
        database: database,
        userId: 'preview-local-user',
        isPreviewMode: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            workspaceRepositoryProvider.overrideWith((ref) async => workspace),
            resourceReportRepositoryProvider.overrideWith(
              (ref) async => reports,
            ),
          ],
          child: const GlobalStudyApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(GlobalStudyApp)),
      );
      container.read(appRouterProvider).go('/profile');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Local preview account'), findsOneWidget);
      expect(
        find.textContaining('PREVIEW_MODE=true is enabled.'),
        findsOneWidget,
      );
      expect(find.text('Account & sync'), findsOneWidget);
      expect(find.text('Sync now'), findsOneWidget);
      expect(find.text('Retry failed items'), findsOneWidget);
      expect(find.text('Changes waiting to sync'), findsOneWidget);

      final syncButton = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Sync now'),
          matching: find.bySubtype<FilledButton>(),
        ),
      );
      expect(syncButton.onPressed, isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pump();
      await workspace.dispose();
      await tester.runAsync(() async {
        await database.close();
      });
    },
  );
}

class FakeAccountWorkspaceRepository extends WorkspaceRepository {
  FakeAccountWorkspaceRepository(AppDatabase database)
    : super(database: database, ownerId: 'preview-local-user', autoSync: false);

  @override
  Stream<int> watchPendingOutboxCount() => Stream.value(1);
}