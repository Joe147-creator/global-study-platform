import 'package:drift/native.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:global_study_platform/core/database/app_database.dart';
import 'package:global_study_platform/core/l10n/app_strings.dart';
import 'package:global_study_platform/features/moderation/application/resource_report_providers.dart';
import 'package:global_study_platform/features/moderation/data/resource_report_repository.dart';
import 'package:global_study_platform/features/moderation/domain/resource_report.dart';
import 'package:global_study_platform/features/moderation/presentation/report_resource_sheet.dart';

void main() {
  testWidgets('report form validates the reason and explains preview handling', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = ResourceReportRepository(
      database: database,
      userId: 'preview-local-user',
      isPreviewMode: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          resourceReportRepositoryProvider.overrideWith(
            (ref) async => repository,
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppStrings.supportedLocales,
          home: const Scaffold(
            body: Center(child: ReportResourceButton(resourceId: 'resource-a')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Report resource'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a reason to continue.'), findsOneWidget);

    await tester.tap(
      find.byType(DropdownButtonFormField<ResourceReportReason>),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other concern').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Reports are not submitted in preview mode.'),
      findsOneWidget,
    );
    expect(await database.select(database.localResourceReports).get(), isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await database.close();
  });
}
