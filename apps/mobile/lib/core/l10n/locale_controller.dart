import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final appLocaleProvider = NotifierProvider<AppLocaleController, Locale?>(
  AppLocaleController.new,
);

class AppLocaleController extends Notifier<Locale?> {
  @override
  Locale? build() => null;

  void setLocale(Locale locale) {
    if (AppLocaleSupported.isSupported(locale)) {
      state = Locale(locale.languageCode);
    }
  }

  void clearOverride() => state = null;
}

class AppLocaleSupported {
  const AppLocaleSupported._();

  static bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'sw';
}
