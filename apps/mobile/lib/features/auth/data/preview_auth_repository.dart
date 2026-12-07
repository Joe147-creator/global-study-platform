import '../../../core/error/app_failure.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

class PreviewAuthRepository implements AuthRepository {
  bool _isSignedIn = true;

  static const _previewUser = AppUser(
    id: 'preview-local-user',
    email: 'preview@local.invalid',
    displayName: 'Local preview',
    role: 'contributor',
  );

  @override
  AppUser? get currentUser => _isSignedIn ? _previewUser : null;

  @override
  Stream<AppUser?> get authChanges => const Stream<AppUser?>.empty();

  AppUser enterPreview() {
    _isSignedIn = true;
    return _previewUser;
  }

  @override
  Future<AppUser> signIn({required String email, required String password}) =>
      _unavailable();

  @override
  Future<AppUser?> register({
    required String email,
    required String password,
    required String displayName,
  }) => _unavailable();

  @override
  Future<void> requestPasswordReset(String email) => _unavailable();

  @override
  Future<void> signOut() async {
    _isSignedIn = false;
  }

  @override
  Future<AppUser> updateProfile({
    required String displayName,
    required String locale,
  }) => _unavailable();

  Never _unavailable() {
    throw const AppFailure(AppFailureCode.configurationMissing);
  }
}
