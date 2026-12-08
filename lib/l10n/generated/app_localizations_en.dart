// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Flutter Bedrock';

  @override
  String get tabSettings => 'Settings';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsTheme => 'Theme';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLogoutConfirm => 'Are you sure you want to sign out?';

  @override
  String get logout => 'Sign out';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageMalay => 'Bahasa Malaysia';

  @override
  String get languageChinese => 'Chinese';

  @override
  String get loginWelcomeBack => 'Let\'s Sign You In';

  @override
  String get loginEmail => 'Email';

  @override
  String get loginEmailRequired => 'Enter your email';

  @override
  String get loginPassword => 'Password';

  @override
  String get loginPasswordRequired => 'Enter your password';

  @override
  String get loginSignIn => 'Sign in';

  @override
  String get exitAppPrompt => 'Swipe again to close the app';

  @override
  String get actionClear => 'Clear';

  @override
  String get actionClose => 'Close';

  @override
  String get actionConfirm => 'Confirm';

  @override
  String get actionRetry => 'Retry';

  @override
  String cachedDataNotice(String time) {
    return 'Showing saved data from $time';
  }

  @override
  String get errorBuildMessage => 'This part of the screen couldn\'t be shown.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get offlineBannerMessage =>
      'You\'re offline. Some things may not load.';

  @override
  String get leaveStartDate => 'Start date';

  @override
  String get leaveType => 'Type';

  @override
  String get teamBoardTitle => 'Team today';

  @override
  String get usersSearchHint => 'Search by name or email';

  @override
  String get profileChangePhoto => 'Change photo';

  @override
  String get momentTimeJustNow => 'Just now';

  @override
  String get momentTimeYesterday => 'Yesterday';

  @override
  String momentTimeSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds ago',
      one: '1 second ago',
    );
    return '$_temp0';
  }

  @override
  String momentTimeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: '1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String momentTimeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String momentTimeDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String eventDurationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String eventDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String get filtersTooltip => 'Sort & filter';

  @override
  String filterRemoveTooltip(String label) {
    return 'Remove $label';
  }

  @override
  String get mediaDownload => 'Download';

  @override
  String get mediaDownloadFailed => 'Couldn\'t download this media.';

  @override
  String get mediaOpenFailed => 'Couldn\'t open this attachment.';

  @override
  String get itemsTitle => 'Items';

  @override
  String get itemsNew => 'New item';

  @override
  String get itemsEdit => 'Edit item';

  @override
  String get itemsSearch => 'Search items';

  @override
  String get itemsEmpty => 'No items yet';

  @override
  String get itemsRetry => 'Try again';

  @override
  String get itemsName => 'Name';

  @override
  String get itemsDescription => 'Description';

  @override
  String get itemsStatus => 'Status';

  @override
  String get itemsActive => 'Active';

  @override
  String get itemsArchived => 'Archived';

  @override
  String get itemsAll => 'All';

  @override
  String get itemsSave => 'Save';

  @override
  String get itemsCancel => 'Cancel';

  @override
  String get itemsDelete => 'Delete';

  @override
  String get itemsDeleteConfirm => 'Delete this item?';

  @override
  String get itemsNameInvalid => 'Enter a name between 1 and 120 characters';

  @override
  String get itemsDescriptionInvalid => 'Use at most 2000 characters';

  @override
  String get itemsError => 'Could not complete this request. Please try again.';

  @override
  String get itemsConflict => 'An item with this name already exists.';

  @override
  String get itemsMore => 'Load more';

  @override
  String get appearanceSystem => 'System';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceDark => 'Dark';

  @override
  String get catalogTitle => 'Component catalog';

  @override
  String get catalogActions => 'Actions';

  @override
  String get catalogInputs => 'Inputs';

  @override
  String get catalogSelection => 'Selection';

  @override
  String get catalogSurfaces => 'Surfaces';

  @override
  String get catalogNavigation => 'Navigation';

  @override
  String get catalogOverlays => 'Overlays';

  @override
  String get catalogFeedback => 'Feedback';

  @override
  String get catalogLists => 'Lists and tables';

  @override
  String get catalogRadius => 'Corner radius';

  @override
  String get catalogBorder => 'Border width';

  @override
  String get catalogDensity => 'Density';

  @override
  String get catalogTextScale => 'Text scale';

  @override
  String get catalogRtl => 'Right to left';

  @override
  String get catalogReducedMotion => 'Reduce motion';

  @override
  String get catalogLoading => 'Loading';

  @override
  String get catalogSample => 'Example';

  @override
  String get catalogDialog => 'Open dialog';

  @override
  String get catalogSheet => 'Open sheet';

  @override
  String get catalogSnackbar => 'Show message';

  @override
  String get catalogDate => 'Choose date';

  @override
  String get catalogTime => 'Choose time';

  @override
  String get catalogRange => 'Choose date range';

  @override
  String get catalogTooltip => 'Helpful information';

  @override
  String get authDemoNotice =>
      'Demo authentication only. Use admin@example.com or viewer@example.com with demo1234.';

  @override
  String get itemsForbidden => 'You do not have permission to change items.';

  @override
  String get catalogApi => 'API scenarios';

  @override
  String get catalogDelay => 'Delay (milliseconds)';

  @override
  String get itemsFieldInvalid => 'The server could not accept this value.';

  @override
  String get scrollToTop => 'Scroll to top';

  @override
  String get catalogMotion => 'Motion';

  @override
  String get catalogMotionHelp =>
      'Build your own spring, value and entrance animations with the shared motion engine. Reduced motion skips the animation.';

  @override
  String get catalogAnimate => 'Animate';

  @override
  String get unsavedChangesTitle => 'Discard changes?';

  @override
  String get unsavedChangesMessage =>
      'You have unsaved changes. If you leave now, they will be lost.';

  @override
  String get unsavedChangesDiscard => 'Discard';

  @override
  String get routeNotFoundTitle => 'Page not found';

  @override
  String get routeNotFoundAction => 'Go home';

  @override
  String get loginSessionExpired =>
      'Your session expired. Sign in again to continue.';

  @override
  String get commonDismiss => 'Dismiss';

  @override
  String get settingsSignedInOffline =>
      'Signed in. Your account details will load when you\'re back online.';

  @override
  String get settingsDevExpireAccess => 'Dev: expire access token';

  @override
  String get settingsDevExpireSession => 'Dev: expire whole session';

  @override
  String get appGateUpdateRequiredTitle => 'Update required';

  @override
  String get appGateUpdateRequiredMessage =>
      'This version is no longer supported. Update to keep using the app.';

  @override
  String get appGateUpdateRequiredNoStore =>
      'This version is no longer supported. Update from your app store to keep using the app.';

  @override
  String get appGateUpdateAvailableTitle => 'Update available';

  @override
  String get appGateUpdateAvailableMessage =>
      'A newer version is ready with the latest fixes and improvements.';

  @override
  String get appGateUpdateAvailableNoStore =>
      'A newer version is ready. Update from your app store.';

  @override
  String get appGateUpdate => 'Update';

  @override
  String get appGateLater => 'Later';

  @override
  String get appGateMaintenanceTitle => 'Under maintenance';

  @override
  String get appGateMaintenanceMessage =>
      'We\'re doing some work. Please try again shortly.';

  @override
  String get appGateResetDemo => 'Dev: reset demo';

  @override
  String get errorMaintenanceMessage =>
      'The service is updating. Please try again in a moment.';

  @override
  String get errorInsecureConnection =>
      'Can\'t connect securely. If you\'re on public or work Wi-Fi, try another network.';

  @override
  String settingsVersion(String version, String build) {
    return 'Version $version ($build)';
  }

  @override
  String get settingsVersionUnknown => 'Version unavailable';

  @override
  String get settingsDevGate => 'Dev: simulate app gate';

  @override
  String get settingsDevGateNormal => 'Normal';

  @override
  String get settingsDevGateUpdateAvailable => 'Update available';

  @override
  String get settingsDevGateForceUpdate => 'Force update';

  @override
  String get settingsDevGateMaintenance => 'Maintenance';

  @override
  String get settingsDevUnreachable => 'Dev: simulate unreachable backend';

  @override
  String get settingsShareUsage => 'Share usage data';

  @override
  String get settingsShareUsageHint =>
      'Usage statistics (never your name or email) help improve the app.';

  @override
  String get settingsRateApp => 'Rate this app';

  @override
  String get settingsDevRemoteConfig => 'Dev: remote config hides New item';
}
