import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:global_study_platform/core/l10n/app_strings.dart';
import 'package:global_study_platform/core/l10n/locale_controller.dart';

void main() {
  test('English and Swahili strings are available', () {
    final english = AppStrings(const Locale('en'));
    final swahili = AppStrings(const Locale('sw'));
    expect(english.homeGreeting, 'Welcome to your learning space');
    expect(swahili.homeGreeting, 'Karibu kwenye nafasi yako ya kujifunzia');
    expect(english.downloadQueue, 'Download queue');
    expect(swahili.downloadQueue, 'Foleni ya vipakuliwa');
    expect(english.queued, 'Waiting to download');
    expect(swahili.queued, 'Inasubiri kupakuliwa');
    expect(english.workspaceTitle, 'Personal study workspace');
    expect(swahili.workspaceTitle, 'Nafasi binafsi ya masomo');
    expect(english.accountAndSync, 'Account & sync');
    expect(swahili.accountAndSync, 'Akaunti na usawazishaji');
    expect(english.reportResource, 'Report resource');
    expect(swahili.reportResource, 'Ripoti nyenzo');
    expect(english.reportReasonRequired, 'Choose a reason to continue.');
    expect(swahili.reportReasonRequired, 'Chagua sababu ili kuendelea.');
    expect(english.syncNow, 'Sync now');
    expect(swahili.syncNow, 'Sawazisha sasa');
    expect(english.syncOffline, 'Offline; changes are saved on this device');
    expect(
      swahili.syncOffline,
      'Nje ya mtandao; mabadiliko yamehifadhiwa kwenye kifaa',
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
