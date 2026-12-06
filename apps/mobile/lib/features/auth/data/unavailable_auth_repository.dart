import '../../../core/error/app_failure.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

class UnavailableAuthRepository implements AuthRepository {
  @override
  AppUser? get currentUser => null;

  @override
  Stream<AppUser?> get authChanges => const Stream<AppUser?>.empty();

  @override
  Future<AppUser> signIn({required String email, required String password}) =>
      _configurationError();

  @override
  Future<AppUser?> register({
    required String email,
    required String password,
    required String displayName,
  }) => _configurationError();

  @override
  Future<void> requestPasswordReset(String email) => _configurationError();

  @override
  Future<void> signOut() => _configurationError();

  @override
  Future<AppUser> updateProfile({
    required String displayName,
    required String locale,
  }) => _configurationError();

  Never _configurationError() {
    throw const AppFailure(AppFailureCode.configurationMissing);
  }
}
