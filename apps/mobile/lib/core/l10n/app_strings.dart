import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static const supportedLocales = <Locale>[Locale('en'), Locale('sw')];
  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  static AppStrings of(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings)!;

  String _text(String key) =>
      _localizedValues[locale.languageCode]?[key] ??
      _localizedValues['en']![key]!;

  String get appTitle => _text('appTitle');
  String get onboardingTitle => _text('onboardingTitle');
  String get onboardingBody => _text('onboardingBody');
  String get getStarted => _text('getStarted');
  String get login => _text('login');
  String get register => _text('register');
  String get createAccount => _text('createAccount');
  String get registrationSent => _text('registrationSent');
  String get loginWelcome => _text('loginWelcome');
  String get email => _text('email');
  String get password => _text('password');
  String get displayName => _text('displayName');
  String get forgotPassword => _text('forgotPassword');
  String get sendRecoveryLink => _text('sendRecoveryLink');
  String get recoverySent => _text('recoverySent');
  String get noAccount => _text('noAccount');
  String get alreadyHaveAccount => _text('alreadyHaveAccount');
  String get homeGreeting => _text('homeGreeting');
  String get homeSubtitle => _text('homeSubtitle');
  String get quickActions => _text('quickActions');
  String get profile => _text('profile');
  String get exploreMaterials => _text('exploreMaterials');
  String get comingSoon => _text('comingSoon');
  String get offlineReady => _text('offlineReady');
  String get offlineReadyDescription => _text('offlineReadyDescription');
  String get role => _text('role');
  String get language => _text('language');
  String get saveChanges => _text('saveChanges');
  String get changesSaved => _text('changesSaved');
  String get signOut => _text('signOut');
  String get emptyHomeTitle => _text('emptyHomeTitle');
  String get emptyHomeBody => _text('emptyHomeBody');
  String get loading => _text('loading');
  String get retry => _text('retry');
  String get authenticationFailed => _text('authenticationFailed');
  String get configurationMissing => _text('configurationMissing');
  String get networkUnavailable => _text('networkUnavailable');
  String get profileUpdateFailed => _text('profileUpdateFailed');
  String get emailRequired => _text('emailRequired');
  String get passwordRequired => _text('passwordRequired');
  String get nameRequired => _text('nameRequired');
  String get discoverMaterials => _text('discoverMaterials');
  String get moderation => _text('moderation');

  static const _localizedValues = <String, Map<String, String>>{
    'en': {
      'appTitle': 'Global Study',
      'onboardingTitle': 'Learning without limits',
      'onboardingBody': 'Find trusted study materials and keep learning, even when you are offline.',
      'getStarted': 'Get started',
      'login': 'Sign in',
      'register': 'Create account',
      'createAccount': 'Create your account',
      'registrationSent': 'Check your email to finish setting up your account.',
      'loginWelcome': 'Welcome back',
      'email': 'Email address',
      'password': 'Password',
      'displayName': 'Your name',
      'forgotPassword': 'Forgot password?',
      'sendRecoveryLink': 'Send recovery link',
      'recoverySent':
          'If the address is registered, a recovery link is on its way.',
      'noAccount': 'New here?',
      'alreadyHaveAccount': 'Already have an account?',
      'homeGreeting': 'Welcome to your learning space',
      'homeSubtitle': 'Your studies, organized around you.',
      'quickActions': 'Quick access',
      'profile': 'Your profile',
      'exploreMaterials': 'Explore materials',
      'comingSoon': 'Study material discovery is coming soon.',
      'offlineReady': 'Offline-ready',
      'offlineReadyDescription':
          'Your saved learning data stays available on this device.',
      'role': 'Account role',
      'language': 'App language',
      'saveChanges': 'Save changes',
      'changesSaved': 'Your preferences were saved.',
      'signOut': 'Sign out',
      'emptyHomeTitle': 'Your learning space is ready',
      'emptyHomeBody': 'Sign in to see your profile and saved study materials.',
      'loading': 'Loading your learning space…',
      'retry': 'Try again',
      'authenticationFailed':
          'We could not complete sign in. Check your details and try again.',
      'configurationMissing':
          'Connect the app to Supabase before using account features.',
      'networkUnavailable': 'The service could not be reached. Check your connection and try again.',
      'profileUpdateFailed':
          'Your profile could not be updated. Please try again.',
      'emailRequired': 'Enter your email address.',
      'passwordRequired': 'Enter your password.',
      'nameRequired': 'Enter your name.',
      'discoverMaterials': 'Discover study materials',
      'moderation': 'Moderation tools',
    },
    'sw': {
      'appTitle': 'Global Study',
      'onboardingTitle': 'Kujifunza bila mipaka',
      'onboardingBody': 'Pata nyenzo za kujifunzia zinazoaminika na uendelee kujifunza hata bila intaneti.',
      'getStarted': 'Anza',
      'login': 'Ingia',
      'register': 'Fungua akaunti',
      'createAccount': 'Fungua akaunti yako',
      'registrationSent':
          'Angalia barua pepe yako ili ukamilishe kufungua akaunti.',
      'loginWelcome': 'Karibu tena',
      'email': 'Barua pepe',
      'password': 'Nenosiri',
      'displayName': 'Jina lako',
      'forgotPassword': 'Umesahau nenosiri?',
      'sendRecoveryLink': 'Tuma kiungo cha kurejesha',
      'recoverySent':
          'Ikiwa anwani imesajiliwa, kiungo cha kurejesha kimetumwa.',
      'noAccount': 'Mgeni hapa?',
      'alreadyHaveAccount': 'Tayari una akaunti?',
      'homeGreeting': 'Karibu kwenye nafasi yako ya kujifunzia',
      'homeSubtitle': 'Masomo yako, yaliyopangwa kwa ajili yako.',
      'quickActions': 'Ufikiaji wa haraka',
      'profile': 'Wasifu wako',
      'exploreMaterials': 'Vinjari nyenzo',
      'comingSoon': 'Ugunduzi wa nyenzo za kujifunzia unakuja hivi karibuni.',
      'offlineReady': 'Tayari kwa matumizi bila intaneti',
      'offlineReadyDescription': 'Data yako ya kujifunzia iliyohifadhiwa inapatikana kwenye kifaa hiki.',
      'role': 'Aina ya akaunti',
      'language': 'Lugha ya programu',
      'saveChanges': 'Hifadhi mabadiliko',
      'changesSaved': 'Mapendeleo yako yamehifadhiwa.',
      'signOut': 'Toka',
      'emptyHomeTitle': 'Nafasi yako ya kujifunzia iko tayari',
      'emptyHomeBody': 'Ingia kuona wasifu wako na nyenzo ulizohifadhi.',
      'loading': 'Inapakia nafasi yako ya kujifunzia…',
      'retry': 'Jaribu tena',
      'authenticationFailed':
          'Kuingia kumeshindikana. Kagua maelezo yako ujaribu tena.',
      'configurationMissing':
          'Unganisha programu na Supabase ili kutumia akaunti.',
      'networkUnavailable':
          'Huduma haipatikani. Kagua muunganisho ujaribu tena.',
      'profileUpdateFailed': 'Wasifu wako haukuweza kusasishwa. Jaribu tena.',
      'emailRequired': 'Weka anwani yako ya barua pepe.',
      'passwordRequired': 'Weka nenosiri lako.',
      'nameRequired': 'Weka jina lako.',
      'discoverMaterials': 'Gundua nyenzo za kujifunzia',
      'moderation': 'Zana za usimamizi',
    },
  };
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => AppStrings.supportedLocales.any(
    (supported) => supported.languageCode == locale.languageCode,
  );

  @override
  Future<AppStrings> load(Locale locale) =>
      SynchronousFuture<AppStrings>(AppStrings(locale));

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}
