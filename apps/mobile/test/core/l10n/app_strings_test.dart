import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:global_study_platform/core/l10n/app_strings.dart';
import 'package:global_study_platform/core/l10n/locale_controller.dart';

void main() {
  test('English and Swahili strings are available', () {
    expect(
      AppStrings(const Locale('en')).homeGreeting,
      'Welcome to your learning space',
    );
    expect(
      AppStrings(const Locale('sw')).homeGreeting,
      'Karibu kwenye nafasi yako ya kujifunzia',
    );
    expect(
      AppStrings.supportedLocales.map((locale) => locale.languageCode),
      containsAll(['en', 'sw']),
    );
  });

  test('locale controller ignores unsupported languages', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(appLocaleProvider.notifier).setLocale(const Locale('sw'));
    expect(container.read(appLocaleProvider), const Locale('sw'));

    container.read(appLocaleProvider.notifier).setLocale(const Locale('fr'));
    expect(container.read(appLocaleProvider), const Locale('sw'));
  });
}
