class AppConfig {
  const AppConfig._();

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isSupabaseConfigured {
    final uri = Uri.tryParse(supabaseUrl);
    final validUrl =
        uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
    final normalizedKey = supabaseAnonKey.toLowerCase();
    final validKey =
        supabaseAnonKey.isNotEmpty &&
        !normalizedKey.contains('your-public') &&
        !normalizedKey.contains('service_role');
    return validUrl && validKey;
  }
}
