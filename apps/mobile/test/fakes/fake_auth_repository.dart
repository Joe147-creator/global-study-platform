import 'dart:async';

import 'package:global_study_platform/core/error/app_failure.dart';
import 'package:global_study_platform/features/auth/domain/app_user.dart';
import 'package:global_study_platform/features/auth/domain/auth_repository.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.currentUser});

  final StreamController<AppUser?> _changes =
      StreamController<AppUser?>.broadcast(sync: true);
  @override
  AppUser? currentUser;
  AppFailure? failureToThrow;

  @override
  Stream<AppUser?> get authChanges => _changes.stream;

  void _throwIfConfigured() {
    final failure = failureToThrow;
    failureToThrow = null;
    if (failure != null) throw failure;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    _throwIfConfigured();
    currentUser = AppUser(
      id: 'user-1',
      email: email,
      displayName: 'Study Learner',
    );
    _changes.add(currentUser);
    return currentUser!;
  }

  @override
  Future<AppUser?> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _throwIfConfigured();
    currentUser = AppUser(id: 'user-1', email: email, displayName: displayName);
    _changes.add(currentUser);
    return currentUser;
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    _throwIfConfigured();
  }

  @override
  Future<void> signOut() async {
    _throwIfConfigured();
    currentUser = null;
    _changes.add(null);
  }

  @override
  Future<AppUser> updateProfile({
    required String displayName,
    required String locale,
  }) async {
    _throwIfConfigured();
    currentUser = currentUser!.copyWith(
      displayName: displayName,
      locale: locale,
    );
    _changes.add(currentUser);
    return currentUser!;
  }

  Future<void> dispose() => _changes.close();
}
