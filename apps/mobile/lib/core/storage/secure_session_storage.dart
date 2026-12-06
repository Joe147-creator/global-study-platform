import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SecureSessionStorage extends LocalStorage {
  SecureSessionStorage({this.storage = const FlutterSecureStorage()});

  static const _sessionKey = 'global_study.supabase_session';
  final FlutterSecureStorage storage;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => storage.containsKey(key: _sessionKey);

  @override
  Future<String?> accessToken() => storage.read(key: _sessionKey);

  @override
  Future<void> removePersistedSession() => storage.delete(key: _sessionKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      storage.write(key: _sessionKey, value: persistSessionString);
}
