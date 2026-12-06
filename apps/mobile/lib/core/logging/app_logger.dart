import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../error/app_failure.dart';

enum AppLogEvent {
  applicationStarted,
  supabaseConfigured,
  authenticationFailed,
  profileUpdateFailed,
}

class AppLogger {
  const AppLogger._();

  static void record(AppLogEvent event, {AppFailureCode? code}) {
    final record = <String, Object?>{
      'level':
          event == AppLogEvent.authenticationFailed ||
              event == AppLogEvent.profileUpdateFailed
          ? 'warning'
          : 'info',
      'event': event.name,
    };
    if (code != null) record['code'] = code.name;
    debugPrint(jsonEncode(record));
  }
}
