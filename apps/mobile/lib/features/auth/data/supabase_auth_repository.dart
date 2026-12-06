import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/logging/app_logger.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  const SupabaseAuthRepository(this._client);

  final SupabaseClient _client;

  @override
  AppUser? get currentUser {
    final user = _client.auth.currentUser;
    return user == null ? null : _toAppUser(user);
  }

  @override
  Stream<AppUser?> get authChanges =>
      _client.auth.onAuthStateChange.asyncMap((event) {
        final user = event.session?.user;
        return user == null ? null : _loadProfile(user);
      });

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AppFailure(AppFailureCode.authenticationFailed);
      }
      return await _loadProfile(user);
    } on AuthException {
      AppLogger.record(AppLogEvent.authenticationFailed);
      throw const AppFailure(AppFailureCode.authenticationFailed);
    } on SocketException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    } on TimeoutException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  @override
  Future<AppUser?> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final response = await _client.auth.signUp(
        email: email,
        password: password,
        data: {'display_name': displayName},
      );
      final user = response.user;
      if (user == null || response.session == null) return null;
      return await _loadProfile(user);
    } on AuthException {
      AppLogger.record(AppLogEvent.authenticationFailed);
      throw const AppFailure(AppFailureCode.authenticationFailed);
    } on SocketException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    } on TimeoutException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  @override
  Future<void> requestPasswordReset(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email);
    } on AuthException {
      AppLogger.record(AppLogEvent.authenticationFailed);
      throw const AppFailure(AppFailureCode.authenticationFailed);
    } on SocketException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    } on TimeoutException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } on AuthException {
      AppLogger.record(AppLogEvent.authenticationFailed);
      throw const AppFailure(AppFailureCode.authenticationFailed);
    } on SocketException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    } on TimeoutException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  @override
  Future<AppUser> updateProfile({
    required String displayName,
    required String locale,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AppFailure(AppFailureCode.authenticationFailed);
    }
    try {
      await _client.from('profiles').upsert({
        'id': user.id,
        'display_name': displayName,
        'locale': locale,
      }, onConflict: 'id');
      return await _loadProfile(user);
    } on PostgrestException {
      AppLogger.record(AppLogEvent.profileUpdateFailed);
      throw const AppFailure(AppFailureCode.profileUpdateFailed);
    } on SocketException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    } on TimeoutException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  AppUser _toAppUser(User user) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final locale = metadata['locale']?.toString();
    return AppUser(
      id: user.id,
      email: user.email ?? '',
      displayName:
          metadata['display_name']?.toString() ??
          metadata['name']?.toString() ??
          '',
      role: 'student',
      locale: locale == 'sw' ? 'sw' : 'en',
    );
  }

  Future<AppUser> _loadProfile(User user) async {
    try {
      final profile = await _client
          .from('profiles')
          .select('display_name, role, locale')
          .eq('id', user.id)
          .maybeSingle();
      if (profile == null) return _toAppUser(user);
      return AppUser(
        id: user.id,
        email: user.email ?? '',
        displayName: profile['display_name']?.toString() ?? '',
        role: profile['role']?.toString() ?? 'student',
        locale: profile['locale'] == 'sw' ? 'sw' : 'en',
      );
    } on PostgrestException {
      AppLogger.record(AppLogEvent.profileUpdateFailed);
      throw const AppFailure(AppFailureCode.profileUpdateFailed);
    } on SocketException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    } on TimeoutException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }
}
