import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const previewModeRequested = bool.fromEnvironment(
    'PREVIEW_MODE',
    defaultValue: false,
  );
  static const isPreviewMode = kDebugMode && previewModeRequested;

  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const storageWorkerUrl = String.fromEnvironment('STORAGE_WORKER_URL');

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

  static bool get isStorageConfigured {
    final uri = Uri.tryParse(storageWorkerUrl);
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }
}
