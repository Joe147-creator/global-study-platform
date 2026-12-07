import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:global_study_platform/app.dart';
import 'package:global_study_platform/core/config/app_config.dart';
import 'package:global_study_platform/core/router/app_router.dart';

void main() {
  testWidgets(
    'debug preview opens sample library without backend credentials',
    skip: !AppConfig.isPreviewMode,
    (tester) async {
      expect(AppConfig.isSupabaseConfigured, isFalse);
      await tester.pumpWidget(const ProviderScope(child: GlobalStudyApp()));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(GlobalStudyApp)),
      );
      container.read(appRouterProvider).go('/explore');
      await tester.pumpAndSettle();

      expect(find.text('Local preview mode'), findsOneWidget);
      expect(find.text('Cell Biology: Core Concepts'), findsOneWidget);
      expect(find.text('Algebra Practice Set'), findsOneWidget);

      container.read(appRouterProvider).go('/upload');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Uploads are disabled in local preview.'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Submit resource'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      final submitButton = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Submit resource'),
      );
      expect(submitButton.onPressed, isNull);

      container.read(appRouterProvider).go('/resources/preview-biology');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.text(
          'Downloads are disabled in local preview. This sample file is metadata only.',
        ),
        findsOneWidget,
      );
    },
  );
}
