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

  testWidgets('public library is available without signing in', (tester) async {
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
    container.read(appRouterProvider).go('/explore');
    await tester.pumpAndSettle();

    expect(find.text('Explore'), findsWidgets);
    expect(find.text('Welcome back'), findsNothing);
    await repository.dispose();
  });

  testWidgets('auth screen back navigation has an onboarding fallback', (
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
    container.read(appRouterProvider).go('/login');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Learning without limits'), findsOneWidget);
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

  testWidgets('upload route is restricted to contributor roles', (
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
    container.read(appRouterProvider).go('/upload');
    await tester.pumpAndSettle();

    expect(find.text('Welcome to your learning space'), findsOneWidget);
    expect(find.text('Share a study resource'), findsNothing);
    await repository.dispose();
  });

  testWidgets('contributors can reach the upload workflow', (tester) async {
    final repository = FakeAuthRepository(
      currentUser: const AppUser(
        id: 'contributor-1',
        email: 'contributor@example.com',
        role: 'contributor',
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
    container.read(appRouterProvider).go('/upload');
    await tester.pumpAndSettle();

    expect(find.text('Share a study resource'), findsOneWidget);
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
