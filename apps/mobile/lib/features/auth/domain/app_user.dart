class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    this.displayName = '',
    this.role = 'student',
    this.locale = 'en',
  });

  final String id;
  final String email;
  final String displayName;
  final String role;
  final String locale;

  AppUser copyWith({String? displayName, String? role, String? locale}) {
    return AppUser(
      id: id,
      email: email,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      locale: locale ?? this.locale,
    );
  }
}
