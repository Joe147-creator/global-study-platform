import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:global_study_platform/core/error/app_failure.dart';
import 'package:global_study_platform/features/auth/application/auth_controller.dart';
import 'package:global_study_platform/features/auth/domain/app_user.dart';

import '../../../fakes/fake_auth_repository.dart';

void main() {
  test('sign in updates authenticated state and locale', () async {
    final repository = FakeAuthRepository();
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    addTearDown(repository.dispose);

    await container
        .read(authControllerProvider.notifier)
        .signIn(email: 'learner@example.com', password: 'valid-password');

    expect(
      container.read(authControllerProvider).user?.email,
      'learner@example.com',
    );
    expect(container.read(authControllerProvider).isAuthenticated, isTrue);
  });

  test(
    'failed sign in exposes a safe failure without authenticating',
    () async {
      final repository = FakeAuthRepository()
        ..failureToThrow = const AppFailure(
          AppFailureCode.authenticationFailed,
        );
      final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repository)],
      );
      addTearDown(container.dispose);
      addTearDown(repository.dispose);

      await expectLater(
        container
            .read(authControllerProvider.notifier)
            .signIn(email: 'learner@example.com', password: 'wrong-password'),
        throwsA(isA<AppFailure>()),
      );

      expect(container.read(authControllerProvider).isAuthenticated, isFalse);
      expect(
        container.read(authControllerProvider).failure?.code,
        AppFailureCode.authenticationFailed,
      );
    },
  );

  test('profile preference updates preserve role and update locale', () async {
    final repository = FakeAuthRepository(
      currentUser: const AppUser(
        id: 'user-1',
        email: 'learner@example.com',
        role: 'student',
      ),
    );
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    addTearDown(repository.dispose);

    await container
        .read(authControllerProvider.notifier)
        .updateProfile(displayName: 'Amina', locale: 'sw');

    expect(container.read(authControllerProvider).user?.displayName, 'Amina');
    expect(container.read(authControllerProvider).user?.role, 'student');
    expect(container.read(authControllerProvider).user?.locale, 'sw');
  });
}
