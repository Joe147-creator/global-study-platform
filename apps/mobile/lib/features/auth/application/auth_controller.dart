import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/l10n/locale_controller.dart';
import '../data/preview_auth_repository.dart';
import '../data/supabase_auth_repository.dart';
import '../data/unavailable_auth_repository.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (AppConfig.isPreviewMode) {
    return PreviewAuthRepository();
  }
  if (!AppConfig.isSupabaseConfigured) {
    return UnavailableAuthRepository();
  }
  return SupabaseAuthRepository(Supabase.instance.client);
});

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthState {
  const AuthState({this.user, this.isLoading = false, this.failure});

  final AppUser? user;
  final bool isLoading;
  final AppFailure? failure;

  bool get isAuthenticated => user != null;
}

class AuthController extends Notifier<AuthState> {
  StreamSubscription<AppUser?>? _authSubscription;

  @override
  AuthState build() {
    final repository = ref.watch(authRepositoryProvider);
    final user = repository.currentUser;
    _authSubscription = repository.authChanges.listen(
      _applyUser,
      onError: (Object error, StackTrace stackTrace) {
        state = AuthState(
          user: repository.currentUser,
          failure: error is AppFailure
              ? error
              : const AppFailure(AppFailureCode.profileUpdateFailed),
        );
      },
    );
    ref.onDispose(() {
      final subscription = _authSubscription;
      if (subscription != null) {
        unawaited(subscription.cancel());
      }
    });
    return AuthState(user: user);
  }

  Future<void> signIn({required String email, required String password}) async {
    state = AuthState(user: state.user, isLoading: true);
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .signIn(email: email, password: password);
      _applyUser(user);
    } on AppFailure catch (failure) {
      state = AuthState(user: state.user, failure: failure);
      rethrow;
    }
  }

  Future<void> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    state = AuthState(user: state.user, isLoading: true);
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .register(email: email, password: password, displayName: displayName);
      _applyUser(user);
    } on AppFailure catch (failure) {
      state = AuthState(user: state.user, failure: failure);
      rethrow;
    }
  }

  Future<void> requestPasswordReset(String email) async {
    state = AuthState(user: state.user, isLoading: true);
    try {
      await ref.read(authRepositoryProvider).requestPasswordReset(email);
      state = AuthState(user: state.user);
    } on AppFailure catch (failure) {
      state = AuthState(user: state.user, failure: failure);
      rethrow;
    }
  }

  Future<void> signOut() async {
    state = AuthState(user: state.user, isLoading: true);
    try {
      await ref.read(authRepositoryProvider).signOut();
      _applyUser(null);
    } on AppFailure catch (failure) {
      state = AuthState(user: state.user, failure: failure);
      rethrow;
    }
  }

  void enterPreview() {
    if (!AppConfig.isPreviewMode) {
      throw const AppFailure(AppFailureCode.configurationMissing);
    }
    final repository = ref.read(authRepositoryProvider);
    if (repository is! PreviewAuthRepository) {
      throw const AppFailure(AppFailureCode.configurationMissing);
    }
    _applyUser(repository.enterPreview());
  }

  Future<void> updateProfile({
    required String displayName,
    required String locale,
  }) async {
    final currentUser = state.user;
    if (currentUser == null) {
      throw const AppFailure(AppFailureCode.authenticationFailed);
    }
    state = AuthState(user: currentUser, isLoading: true);
    try {
      final updatedUser = await ref
          .read(authRepositoryProvider)
          .updateProfile(displayName: displayName, locale: locale);
      _applyUser(updatedUser);
    } on AppFailure catch (failure) {
      state = AuthState(user: currentUser, failure: failure);
      rethrow;
    }
  }

  void _applyUser(AppUser? user) {
    if (user == null) {
      ref.read(appLocaleProvider.notifier).clearOverride();
    } else {
      ref.read(appLocaleProvider.notifier).setLocale(Locale(user.locale));
    }
    state = AuthState(user: user);
  }
}
