import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:global_study_platform/app.dart';
import 'package:global_study_platform/core/router/app_router.dart';
import 'package:global_study_platform/features/auth/application/auth_controller.dart';
import 'package:global_study_platform/features/auth/domain/app_user.dart';

import '../../fakes/fake_auth_repository.dart';

void main() {
  testWidgets('unauthenticated users are redirected from protected routes', (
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

    final container = ProviderScope.containerOf(
      tester.element(find.byType(GlobalStudyApp)),
    );
    container.read(appRouterProvider).go('/home');
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    await repository.dispose();
  });

  testWidgets('authenticated students cannot access moderator routes', (
    tester,
  ) async {
    final repository = FakeAuthRepository(
      currentUser: const AppUser(id: 'student-1', email: 'student@example.com'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const GlobalStudyApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(GlobalStudyApp)),
    );
    container.read(appRouterProvider).go('/moderation');
    await tester.pumpAndSettle();

    expect(find.text('Welcome to your learning space'), findsOneWidget);
    expect(find.text('Moderation tools'), findsNothing);
    await repository.dispose();
  });

  testWidgets('moderators can access moderator routes', (tester) async {
    final repository = FakeAuthRepository(
      currentUser: const AppUser(
        id: 'moderator-1',
        email: 'moderator@example.com',
        role: 'moderator',
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
        child: const GlobalStudyApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(GlobalStudyApp)),
    );
    container.read(appRouterProvider).go('/moderation');
    await tester.pumpAndSettle();

    expect(find.text('Moderation tools'), findsOneWidget);
    await repository.dispose();
  });
}
