import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:global_study_platform/app.dart';
import 'package:global_study_platform/core/config/app_config.dart';
import 'package:global_study_platform/features/auth/application/auth_controller.dart';
import 'package:global_study_platform/features/auth/domain/app_user.dart';
import 'package:global_study_platform/features/home/presentation/offline_status_indicator.dart';

import 'fakes/fake_auth_repository.dart';

void main() {
  testWidgets('dashboard renders profile quick access and offline status', (
    tester,
  ) async {
    final repository = FakeAuthRepository(
      currentUser: const AppUser(
        id: 'student-1',
        email: 'student@example.com',
        displayName: 'Amina',
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const GlobalStudyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to your learning space'), findsOneWidget);
    expect(find.text('Amina · student'), findsOneWidget);
    expect(find.byType(OfflineStatusIndicator), findsOneWidget);

    await repository.dispose();
  });

  testWidgets('unauthenticated app presents localized onboarding', (
    tester,
  ) async {
    final repository = FakeAuthRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const GlobalStudyApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Learning without limits'), findsOneWidget);
    expect(
      find.text(
        AppConfig.isPreviewMode ? 'Explore local preview' : 'Get started',
      ),
      findsOneWidget,
    );

    await repository.dispose();
  });
}
