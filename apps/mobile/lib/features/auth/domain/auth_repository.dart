import 'app_user.dart';

abstract interface class AuthRepository {
  AppUser? get currentUser;

  Stream<AppUser?> get authChanges;

  Future<AppUser> signIn({required String email, required String password});

  Future<AppUser?> register({
    required String email,
    required String password,
    required String displayName,
  });

  Future<void> requestPasswordReset(String email);

  Future<void> signOut();

  Future<AppUser> updateProfile({
    required String displayName,
    required String locale,
  });
}
