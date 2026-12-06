import '../l10n/app_strings.dart';

enum AppFailureCode {
  configurationMissing,
  authenticationFailed,
  networkUnavailable,
  profileUpdateFailed,
}

class AppFailure implements Exception {
  const AppFailure(this.code);

  final AppFailureCode code;

  String userMessage(AppStrings strings) => switch (code) {
    AppFailureCode.configurationMissing => strings.configurationMissing,
    AppFailureCode.authenticationFailed => strings.authenticationFailed,
    AppFailureCode.networkUnavailable => strings.networkUnavailable,
    AppFailureCode.profileUpdateFailed => strings.profileUpdateFailed,
  };
}
