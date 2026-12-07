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
  String get accountAndSync => _text('accountAndSync');
  String get signedInAccount => _text('signedInAccount');
  String get previewAccount => _text('previewAccount');
  String get guestAccount => _text('guestAccount');
  String get previewAccountExplanation => _text('previewAccountExplanation');
  String get guestAccountExplanation => _text('guestAccountExplanation');
  String get signOutConfirmation => _text('signOutConfirmation');
  String get signOutDescription => _text('signOutDescription');
  String get profilePreviewReadOnly => _text('profilePreviewReadOnly');
  String get syncStatusLabel => _text('syncStatusLabel');
  String get pendingOutboxCount => _text('pendingOutboxCount');
  String get pendingReportsCount => _text('pendingReportsCount');
  String get localStorageOverview => _text('localStorageOverview');
  String get cachedResourceCount => _text('cachedResourceCount');
  String get downloadedFileCount => _text('downloadedFileCount');
  String get syncNow => _text('syncNow');
  String get retryFailed => _text('retryFailed');
  String get syncUnavailable => _text('syncUnavailable');
  String get syncActionComplete => _text('syncActionComplete');
  String get appInfo => _text('appInfo');
  String get reportResource => _text('reportResource');
  String get reportResourceDescription => _text('reportResourceDescription');
  String get reportReason => _text('reportReason');
  String get reportReasonRequired => _text('reportReasonRequired');
  String get reportReasonInaccurate => _text('reportReasonInaccurate');
  String get reportReasonCopyright => _text('reportReasonCopyright');
  String get reportReasonInappropriate => _text('reportReasonInappropriate');
  String get reportReasonPrivacy => _text('reportReasonPrivacy');
  String get reportReasonOther => _text('reportReasonOther');
  String get reportDetails => _text('reportDetails');
  String get reportDetailsHint => _text('reportDetailsHint');
  String get submitReport => _text('submitReport');
  String get reportSubmitted => _text('reportSubmitted');
  String get reportQueuedOffline => _text('reportQueuedOffline');
  String get previewReportNotSent => _text('previewReportNotSent');
  String get reportSignInRequired => _text('reportSignInRequired');
  String get reportDetailsTooLong => _text('reportDetailsTooLong');
  String get cancel => _text('cancel');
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
  String get explore => _text('explore');
  String get upload => _text('upload');
  String get myLibrary => _text('myLibrary');
  String get downloads => _text('downloads');
  String get searchMaterials => _text('searchMaterials');
  String get filter => _text('filter');
  String get sort => _text('sort');
  String get recent => _text('recent');
  String get popular => _text('popular');
  String get related => _text('related');
  String get popularityDisclaimer => _text('popularityDisclaimer');
  String get applyFilters => _text('applyFilters');
  String get clearFilters => _text('clearFilters');
  String get noResults => _text('noResults');
  String get loadMore => _text('loadMore');
  String get resourceDetails => _text('resourceDetails');
  String get resourceType => _text('resourceType');
  String get academicYear => _text('academicYear');
  String get fileFormat => _text('fileFormat');
  String get country => _text('country');
  String get educationLevel => _text('educationLevel');
  String get institution => _text('institution');
  String get programme => _text('programme');
  String get course => _text('course');
  String get subject => _text('subject');
  String get topic => _text('topic');
  String get licence => _text('licence');
  String get publicVisibility => _text('publicVisibility');
  String get privateVisibility => _text('privateVisibility');
  String get fileSize => _text('fileSize');
  String get download => _text('download');
  String get downloaded => _text('downloaded');
  String get downloadFailed => _text('downloadFailed');
  String get downloadProgress => _text('downloadProgress');
  String get uploadTitle => _text('uploadTitle');
  String get chooseFile => _text('chooseFile');
  String get title => _text('title');
  String get description => _text('description');
  String get selectLicence => _text('selectLicence');
  String get chooseVisibility => _text('chooseVisibility');
  String get publicUpload => _text('publicUpload');
  String get privateUpload => _text('privateUpload');
  String get uploadProgress => _text('uploadProgress');
  String get startUpload => _text('startUpload');
  String get cancelUpload => _text('cancelUpload');
  String get cancelDownload => _text('cancelDownload');
  String get retryUpload => _text('retryUpload');
  String get withdraw => _text('withdraw');
  String get withdrawn => _text('withdrawn');
  String get uploadComplete => _text('uploadComplete');
  String get uploadFailed => _text('uploadFailed');
  String get unsupportedFile => _text('unsupportedFile');
  String get loginToUpload => _text('loginToUpload');
  String get myDownloads => _text('myDownloads');
  String get offlineAvailable => _text('offlineAvailable');
  String get validationPending => _text('validationPending');
  String get downloadCount => _text('downloadCount');
  String get resourceNotFound => _text('resourceNotFound');
  String get filters => _text('filters');
  String get fileSelected => _text('fileSelected');
  String get noDownloads => _text('noDownloads');
  String get relatedMaterials => _text('relatedMaterials');
  String get libraryLoadFailed => _text('libraryLoadFailed');
  String get uploadDescription => _text('uploadDescription');
  String get optional => _text('optional');
  String get removeDownload => _text('removeDownload');
  String get downloadQueue => _text('downloadQueue');
  String get queued => _text('queued');
  String get openOffline => _text('openOffline');
  String get openOfflineFailed => _text('openOfflineFailed');
  String get explorePreview => _text('explorePreview');
  String get previewMode => _text('previewMode');
  String get previewDescription => _text('previewDescription');
  String get previewUploadsDisabled => _text('previewUploadsDisabled');
  String get previewDownloadsDisabled => _text('previewDownloadsDisabled');
  String get workspaceTitle => _text('workspaceTitle');
  String get workspaceSaved => _text('workspaceSaved');
  String get saveResourceOffline => _text('saveResourceOffline');
  String get removeSavedResource => _text('removeSavedResource');
  String get workspaceFolders => _text('workspaceFolders');
  String get workspaceNotes => _text('workspaceNotes');
  String get workspaceBookmarks => _text('workspaceBookmarks');
  String get workspaceProgress => _text('workspaceProgress');
  String get syncSynced => _text('syncSynced');
  String get syncPending => _text('syncPending');
  String get syncSyncing => _text('syncSyncing');
  String get syncOffline => _text('syncOffline');
  String get syncError => _text('syncError');
  String get syncConflict => _text('syncConflict');
  String get keepLocalChanges => _text('keepLocalChanges');
  String get useServerVersion => _text('useServerVersion');
  String get createNote => _text('createNote');
  String get editNote => _text('editNote');
  String get saveNote => _text('saveNote');
  String get deleteNote => _text('deleteNote');
  String get pinNote => _text('pinNote');
  String get archiveNote => _text('archiveNote');
  String get noteTitle => _text('noteTitle');
  String get noteBody => _text('noteBody');
  String get tags => _text('tags');
  String get folder => _text('folder');
  String get parentFolder => _text('parentFolder');
  String get noFolder => _text('noFolder');
  String get noFolders => _text('noFolders');
  String get createFolder => _text('createFolder');
  String get folderName => _text('folderName');
  String get folderDescription => _text('folderDescription');
  String get noNotes => _text('noNotes');
  String get noteSaved => _text('noteSaved');
  String get noteDeleted => _text('noteDeleted');
  String get linkedResource => _text('linkedResource');
  String get bookmark => _text('bookmark');
  String get removeBookmark => _text('removeBookmark');
  String get addHighlight => _text('addHighlight');
  String get selectedText => _text('selectedText');
  String get annotation => _text('annotation');
  String get noAnnotations => _text('noAnnotations');
  String get updateProgress => _text('updateProgress');
  String get pageNumber => _text('pageNumber');
  String get markCompleted => _text('markCompleted');
  String get noProgress => _text('noProgress');
  String get progressCompleted => _text('progressCompleted');
  String get progressInProgress => _text('progressInProgress');
  String get progressNotStarted => _text('progressNotStarted');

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
      'accountAndSync': 'Account & sync',
      'signedInAccount': 'Signed-in account',
      'previewAccount': 'Local preview account',
      'guestAccount': 'Guest',
      'previewAccountExplanation':
          'PREVIEW_MODE=true is enabled. Sample content and study notes stay on this device; no account or backend requests are used.',
      'guestAccountExplanation':
          'Sign in to sync your study workspace and submit content reports.',
      'signOutConfirmation': 'Sign out of Global Study?',
      'signOutDescription':
          'Offline files and study notes will remain on this device.',
      'profilePreviewReadOnly': 'Profile editing is unavailable in local preview.',
      'syncStatusLabel': 'Sync status',
      'pendingOutboxCount': 'Changes waiting to sync',
      'pendingReportsCount': 'Reports waiting to submit',
      'localStorageOverview': 'Local offline storage',
      'cachedResourceCount': 'Saved resource details',
      'downloadedFileCount': 'Downloaded files',
      'syncNow': 'Sync now',
      'retryFailed': 'Retry failed items',
      'syncUnavailable':
          'Connect and sign in to a configured Supabase project to sync.',
      'syncActionComplete': 'Sync check finished.',
      'appInfo': 'Study and share learning resources around the world.',
      'reportResource': 'Report resource',
      'reportResourceDescription':
          'Tell us what should be reviewed. Reports are private to you and the moderation team.',
      'reportReason': 'Reason for report',
      'reportReasonRequired': 'Choose a reason to continue.',
      'reportReasonInaccurate': 'Incorrect or misleading information',
      'reportReasonCopyright': 'Copyright or permission concern',
      'reportReasonInappropriate': 'Inappropriate or harmful content',
      'reportReasonPrivacy': 'Personal information or privacy concern',
      'reportReasonOther': 'Other concern',
      'reportDetails': 'Additional details',
      'reportDetailsHint': 'Optional. Do not include sensitive personal information.',
      'submitReport': 'Submit report',
      'reportSubmitted': 'Thank you. Your report was submitted for review.',
      'reportQueuedOffline':
          'Your report is saved on this device and will retry when you sync.',
      'previewReportNotSent':
          'Reports are not submitted in preview mode. Sign in with a configured backend to send one.',
      'reportSignInRequired': 'Sign in to submit a resource report.',
      'reportDetailsTooLong': 'Details must be 2000 characters or fewer.',
      'cancel': 'Cancel',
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
      'explore': 'Explore',
      'upload': 'Upload',
      'myLibrary': 'My library',
      'downloads': 'Downloads',
      'searchMaterials': 'Search study materials',
      'filter': 'Filter',
      'sort': 'Sort',
      'recent': 'Recent',
      'popular': 'Popular',
      'related': 'Related',
      'popularityDisclaimer': 'Download activity is a popularity signal, not a measure of academic quality.',
      'applyFilters': 'Apply filters',
      'clearFilters': 'Clear filters',
      'noResults': 'No study materials match your search yet.',
      'loadMore': 'Load more',
      'resourceDetails': 'Resource details',
      'resourceType': 'Resource type',
      'academicYear': 'Academic year',
      'fileFormat': 'File format',
      'country': 'Country',
      'educationLevel': 'Education level',
      'institution': 'Institution',
      'programme': 'Programme',
      'course': 'Course',
      'subject': 'Subject',
      'topic': 'Topic',
      'licence': 'Licence',
      'publicVisibility': 'Public',
      'privateVisibility': 'Private',
      'fileSize': 'File size',
      'download': 'Download for offline use',
      'downloaded': 'Available offline',
      'downloadFailed':
          'The resource could not be downloaded. Please try again.',
      'downloadProgress': 'Downloading resource',
      'uploadTitle': 'Share a study resource',
      'chooseFile': 'Choose a PDF, JPEG, or PNG',
      'title': 'Title',
      'description': 'Description',
      'selectLicence': 'Select a licence',
      'chooseVisibility': 'Who can access this resource?',
      'publicUpload': 'Public — submit for review before publication',
      'privateUpload': 'Private — only you and authorized moderators',
      'uploadProgress': 'Uploading and validating file',
      'startUpload': 'Submit resource',
      'cancelUpload': 'Cancel upload',
      'cancelDownload': 'Cancel download',
      'retryUpload': 'Retry upload',
      'withdraw': 'Withdraw resource',
      'withdrawn':
          'The resource was withdrawn and is no longer available publicly.',
      'uploadComplete':
          'Resource submitted. Validation and moderation are pending.',
      'uploadFailed': 'The resource could not be uploaded. Please try again.',
      'unsupportedFile': 'Choose a PDF, JPEG, or PNG file up to 20 MB.',
      'loginToUpload': 'Sign in with a contributor account to upload.',
      'myDownloads': 'My offline materials',
      'offlineAvailable': 'Saved on this device',
      'validationPending': 'Server validation and moderation are pending.',
      'downloadCount': 'Downloads',
      'resourceNotFound': 'This resource is unavailable or has been removed.',
      'filters': 'Study material filters',
      'fileSelected': 'Selected file',
      'noDownloads':
          'Downloaded materials will appear here for offline access.',
      'relatedMaterials': 'Related materials',
      'libraryLoadFailed': 'Study materials could not be loaded. Check your connection and try again.',
      'uploadDescription': 'Choose a licence and visibility. Public resources are reviewed before they can be published.',
      'optional': 'Optional',
      'removeDownload': 'Remove downloaded file',
      'downloadQueue': 'Download queue',
      'queued': 'Waiting to download',
      'openOffline': 'Open offline file',
      'openOfflineFailed': 'No app could open this downloaded file.',
      'explorePreview': 'Explore local preview',
      'previewMode': 'Local preview mode',
      'previewDescription': 'Sample content only. Sign-in, uploads, and downloads are disabled; nothing is sent to a backend.',
      'previewUploadsDisabled': 'Uploads are disabled in local preview. Connect Supabase and the storage Worker to publish resources.',
      'previewDownloadsDisabled': 'Downloads are disabled in local preview. This sample file is metadata only.',
      'workspaceTitle': 'Personal study workspace',
      'workspaceSaved': 'Saved & offline',
      'saveResourceOffline': 'Save resource details offline',
      'removeSavedResource': 'Remove saved resource',
      'workspaceFolders': 'Folders',
      'workspaceNotes': 'Notes',
      'workspaceBookmarks': 'Bookmarks & highlights',
      'workspaceProgress': 'Recent progress',
      'syncSynced': 'All changes synced',
      'syncPending': 'Changes waiting to sync',
      'syncSyncing': 'Syncing changes',
      'syncOffline': 'Offline; changes are saved on this device',
      'syncError': 'Sync needs attention',
      'syncConflict':
          'A newer server edit exists. Your local edit is preserved.',
      'keepLocalChanges': 'Keep my edit',
      'useServerVersion': 'Use server copy',
      'createNote': 'New note',
      'editNote': 'Edit note',
      'saveNote': 'Save note',
      'deleteNote': 'Delete note',
      'pinNote': 'Pin note',
      'archiveNote': 'Archive note',
      'noteTitle': 'Note title',
      'noteBody': 'Write your study notes in Markdown',
      'tags': 'Tags (comma separated)',
      'folder': 'Folder',
      'parentFolder': 'Parent folder',
      'noFolder': 'No folder',
      'noFolders': 'Create a folder to organize your study notes.',
      'createFolder': 'Create folder',
      'folderName': 'Folder name',
      'folderDescription': 'Description',
      'noNotes': 'Your study notes will appear here.',
      'noteSaved': 'Note saved on this device.',
      'noteDeleted': 'Note deleted.',
      'linkedResource': 'Linked resource ID (optional)',
      'bookmark': 'Add bookmark',
      'removeBookmark': 'Remove bookmark',
      'addHighlight': 'Add highlight or annotation',
      'selectedText': 'Highlighted text',
      'annotation': 'Annotation note',
      'noAnnotations': 'No bookmarks or highlights yet.',
      'updateProgress': 'Update reading progress',
      'pageNumber': 'Page number',
      'markCompleted': 'Mark as completed',
      'noProgress': 'Recently opened resources will appear here.',
      'progressCompleted': 'Completed',
      'progressInProgress': 'In progress',
      'progressNotStarted': 'Not started',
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
      'accountAndSync': 'Akaunti na usawazishaji',
      'signedInAccount': 'Akaunti iliyoingia',
      'previewAccount': 'Akaunti ya mwonekano wa majaribio',
      'guestAccount': 'Mgeni',
      'previewAccountExplanation':
          'PREVIEW_MODE=true imewashwa. Maudhui ya mfano na madokezo yatabaki kwenye kifaa hiki; akaunti au maombi ya seva hayatatumika.',
      'guestAccountExplanation':
          'Ingia ili kusawazisha nafasi yako ya masomo na kutuma ripoti za maudhui.',
      'signOutConfirmation': 'Utoke kwenye Global Study?',
      'signOutDescription':
          'Faili na madokezo yaliyohifadhiwa kwenye kifaa hiki yatabaki.',
      'profilePreviewReadOnly': 'Wasifu hauwezi kuhaririwa kwenye mwonekano wa majaribio.',
      'syncStatusLabel': 'Hali ya usawazishaji',
      'pendingOutboxCount': 'Mabadiliko yanayosubiri kusawazishwa',
      'pendingReportsCount': 'Ripoti zinazosubiri kutumwa',
      'localStorageOverview': 'Hifadhi ya kifaa bila intaneti',
      'cachedResourceCount': 'Maelezo ya nyenzo zilizohifadhiwa',
      'downloadedFileCount': 'Faili zilizopakuliwa',
      'syncNow': 'Sawazisha sasa',
      'retryFailed': 'Jaribu tena vilivyoshindwa',
      'syncUnavailable':
          'Unganisha na uingie kwenye mradi wa Supabase ili kusawazisha.',
      'syncActionComplete': 'Ukaguzi wa usawazishaji umekamilika.',
      'appInfo': 'Jifunze na ushiriki nyenzo za elimu duniani kote.',
      'reportResource': 'Ripoti nyenzo',
      'reportResourceDescription':
          'Eleza jambo linalohitaji kukaguliwa. Ripoti ni ya faragha kwako na timu ya usimamizi.',
      'reportReason': 'Sababu ya ripoti',
      'reportReasonRequired': 'Chagua sababu ili kuendelea.',
      'reportReasonInaccurate': 'Taarifa zisizo sahihi au zinazopotosha',
      'reportReasonCopyright': 'Wasiwasi wa hakimiliki au ruhusa',
      'reportReasonInappropriate': 'Maudhui yasiyofaa au yenye madhara',
      'reportReasonPrivacy': 'Wasiwasi wa taarifa binafsi au faragha',
      'reportReasonOther': 'Wasiwasi mwingine',
      'reportDetails': 'Maelezo ya ziada',
      'reportDetailsHint': 'Si lazima. Usijumuishe taarifa binafsi nyeti.',
      'submitReport': 'Tuma ripoti',
      'reportSubmitted': 'Asante. Ripoti yako imetumwa ikaguliwe.',
      'reportQueuedOffline':
          'Ripoti yako imehifadhiwa kwenye kifaa na itajaribiwa tena ukisawazisha.',
      'previewReportNotSent':
          'Ripoti hazitumwi kwenye mwonekano wa majaribio. Ingia kwenye seva iliyosanidiwa ili kuituma.',
      'reportSignInRequired': 'Ingia ili kutuma ripoti ya nyenzo.',
      'reportDetailsTooLong': 'Maelezo yasizidi herufi 2000.',
      'cancel': 'Ghairi',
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
      'explore': 'Vinjari',
      'upload': 'Pakia',
      'myLibrary': 'Maktaba yangu',
      'downloads': 'Vipakuliwa',
      'searchMaterials': 'Tafuta nyenzo za kujifunzia',
      'filter': 'Chuja',
      'sort': 'Panga',
      'recent': 'Za hivi karibuni',
      'popular': 'Maarufu',
      'related': 'Zinazohusiana',
      'popularityDisclaimer':
          'Idadi ya vipakuliwa inaonyesha umaarufu tu, si ubora wa kitaaluma.',
      'applyFilters': 'Tumia vichujio',
      'clearFilters': 'Ondoa vichujio',
      'noResults': 'Hakuna nyenzo zinazolingana na utafutaji wako kwa sasa.',
      'loadMore': 'Pakia zaidi',
      'resourceDetails': 'Maelezo ya nyenzo',
      'resourceType': 'Aina ya nyenzo',
      'academicYear': 'Mwaka wa masomo',
      'fileFormat': 'Muundo wa faili',
      'country': 'Nchi',
      'educationLevel': 'Kiwango cha elimu',
      'institution': 'Taasisi',
      'programme': 'Programu ya masomo',
      'course': 'Kozi',
      'subject': 'Somo',
      'topic': 'Mada',
      'licence': 'Leseni',
      'publicVisibility': 'Umma',
      'privateVisibility': 'Binafsi',
      'fileSize': 'Ukubwa wa faili',
      'download': 'Pakua kwa matumizi bila intaneti',
      'downloaded': 'Inapatikana bila intaneti',
      'downloadFailed': 'Nyenzo haikuweza kupakuliwa. Tafadhali jaribu tena.',
      'downloadProgress': 'Inapakua nyenzo',
      'uploadTitle': 'Shiriki nyenzo ya kujifunzia',
      'chooseFile': 'Chagua PDF, JPEG au PNG',
      'title': 'Kichwa',
      'description': 'Maelezo',
      'selectLicence': 'Chagua leseni',
      'chooseVisibility': 'Nani anaweza kufikia nyenzo hii?',
      'publicUpload': 'Umma — itakaguliwa kabla ya kuchapishwa',
      'privateUpload': 'Binafsi — wewe na wasimamizi walioidhinishwa tu',
      'uploadProgress': 'Inapakia na kuthibitisha faili',
      'startUpload': 'Wasilisha nyenzo',
      'cancelUpload': 'Ghairi upakiaji',
      'cancelDownload': 'Ghairi upakuaji',
      'retryUpload': 'Jaribu kupakia tena',
      'withdraw': 'Ondoa nyenzo',
      'withdrawn': 'Nyenzo imeondolewa na haipatikani tena kwa umma.',
      'uploadComplete':
          'Nyenzo imewasilishwa. Uthibitishaji na ukaguzi unasubiri.',
      'uploadFailed': 'Nyenzo haikuweza kupakiwa. Tafadhali jaribu tena.',
      'unsupportedFile': 'Chagua PDF, JPEG au PNG isiyozidi MB 20.',
      'loginToUpload': 'Ingia kwa akaunti ya mchangiaji ili kupakia.',
      'myDownloads': 'Nyenzo zangu za nje ya mtandao',
      'offlineAvailable': 'Imehifadhiwa kwenye kifaa hiki',
      'validationPending': 'Uthibitishaji na ukaguzi wa seva unasubiri.',
      'downloadCount': 'Vipakuliwa',
      'resourceNotFound': 'Nyenzo hii haipatikani au imeondolewa.',
      'filters': 'Vichujio vya nyenzo za masomo',
      'fileSelected': 'Faili iliyochaguliwa',
      'noDownloads':
          'Nyenzo zilizopakuliwa zitaonekana hapa kwa matumizi bila intaneti.',
      'relatedMaterials': 'Nyenzo zinazohusiana',
      'libraryLoadFailed':
          'Nyenzo hazikuweza kupakiwa. Kagua muunganisho ujaribu tena.',
      'uploadDescription': 'Chagua leseni na mwonekano. Nyenzo za umma hukaguliwa kabla ya kuchapishwa.',
      'optional': 'Si lazima',
      'removeDownload': 'Ondoa faili lililopakuliwa',
      'downloadQueue': 'Foleni ya vipakuliwa',
      'queued': 'Inasubiri kupakuliwa',
      'openOffline': 'Fungua faili bila intaneti',
      'openOfflineFailed': 'Hakuna programu iliyoweza kufungua faili hili.',
      'explorePreview': 'Tazama onyesho la ndani',
      'previewMode': 'Hali ya onyesho la ndani',
      'previewDescription': 'Maudhui ni ya mfano tu. Kuingia, kupakia na kupakua kumezimwa; hakuna data inayotumwa kwa seva.',
      'previewUploadsDisabled': 'Upakiaji umezimwa kwenye onyesho la ndani. Unganisha Supabase na Worker ya hifadhi ili kuchapisha nyenzo.',
      'previewDownloadsDisabled': 'Upakuaji umezimwa kwenye onyesho la ndani. Faili hii ya mfano ina taarifa tu.',
      'workspaceTitle': 'Nafasi binafsi ya masomo',
      'workspaceSaved': 'Zilizohifadhiwa na za nje ya mtandao',
      'saveResourceOffline': 'Hifadhi maelezo ya nyenzo bila intaneti',
      'removeSavedResource': 'Ondoa nyenzo iliyohifadhiwa',
      'workspaceFolders': 'Mafolda',
      'workspaceNotes': 'Madokezo',
      'workspaceBookmarks': 'Alamisho na vivutio',
      'workspaceProgress': 'Maendeleo ya hivi karibuni',
      'syncSynced': 'Mabadiliko yote yamesawazishwa',
      'syncPending': 'Mabadiliko yanasubiri kusawazishwa',
      'syncSyncing': 'Inasawazisha mabadiliko',
      'syncOffline': 'Nje ya mtandao; mabadiliko yamehifadhiwa kwenye kifaa',
      'syncError': 'Usawazishaji unahitaji kuangaliwa',
      'syncConflict': 'Kuna mabadiliko mapya zaidi seva. Mabadiliko yako ya ndani yamehifadhiwa.',
      'keepLocalChanges': 'Hifadhi mabadiliko yangu',
      'useServerVersion': 'Tumia nakala ya seva',
      'createNote': 'Dokezo jipya',
      'editNote': 'Hariri dokezo',
      'saveNote': 'Hifadhi dokezo',
      'deleteNote': 'Futa dokezo',
      'pinNote': 'Bandika dokezo',
      'archiveNote': 'Weka dokezo kwenye kumbukumbu',
      'noteTitle': 'Kichwa cha dokezo',
      'noteBody': 'Andika madokezo yako ya masomo kwa Markdown',
      'tags': 'Lebo (tenganisha kwa koma)',
      'folder': 'Folda',
      'parentFolder': 'Folda mama',
      'noFolder': 'Bila folda',
      'noFolders': 'Tengeneza folda kupanga madokezo yako.',
      'createFolder': 'Tengeneza folda',
      'folderName': 'Jina la folda',
      'folderDescription': 'Maelezo',
      'noNotes': 'Madokezo yako ya masomo yataonekana hapa.',
      'noteSaved': 'Dokezo limehifadhiwa kwenye kifaa hiki.',
      'noteDeleted': 'Dokezo limefutwa.',
      'linkedResource': 'Kitambulisho cha nyenzo iliyounganishwa (si lazima)',
      'bookmark': 'Ongeza alamisho',
      'removeBookmark': 'Ondoa alamisho',
      'addHighlight': 'Ongeza kivutio au ufafanuzi',
      'selectedText': 'Maandishi yaliyoangaziwa',
      'annotation': 'Dokezo la ufafanuzi',
      'noAnnotations': 'Bado hakuna alamisho au vivutio.',
      'updateProgress': 'Sasisha maendeleo ya kusoma',
      'pageNumber': 'Nambari ya ukurasa',
      'markCompleted': 'Weka kuwa imekamilika',
      'noProgress': 'Nyenzo ulizofungua hivi karibuni zitaonekana hapa.',
      'progressCompleted': 'Imekamilika',
      'progressInProgress': 'Inaendelea',
      'progressNotStarted': 'Haijaanza',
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
