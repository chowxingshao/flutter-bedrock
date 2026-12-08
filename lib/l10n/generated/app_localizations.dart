import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ms.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ms'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Flutter Bedrock'**
  String get appTitle;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsTheme;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLogoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to sign out?'**
  String get settingsLogoutConfirm;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get logout;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageMalay.
  ///
  /// In en, this message translates to:
  /// **'Bahasa Malaysia'**
  String get languageMalay;

  /// No description provided for @languageChinese.
  ///
  /// In en, this message translates to:
  /// **'Chinese'**
  String get languageChinese;

  /// No description provided for @loginWelcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Let\'s Sign You In'**
  String get loginWelcomeBack;

  /// No description provided for @loginEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get loginEmail;

  /// No description provided for @loginEmailRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get loginEmailRequired;

  /// No description provided for @loginPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPassword;

  /// No description provided for @loginPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get loginPasswordRequired;

  /// No description provided for @loginSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginSignIn;

  /// No description provided for @exitAppPrompt.
  ///
  /// In en, this message translates to:
  /// **'Swipe again to close the app'**
  String get exitAppPrompt;

  /// No description provided for @actionClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get actionClear;

  /// No description provided for @actionClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get actionClose;

  /// No description provided for @actionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get actionConfirm;

  /// No description provided for @actionRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get actionRetry;

  /// Shown above data read from the local database while it cannot be refreshed.
  ///
  /// In en, this message translates to:
  /// **'Showing saved data from {time}'**
  String cachedDataNotice(String time);

  /// No description provided for @errorBuildMessage.
  ///
  /// In en, this message translates to:
  /// **'This part of the screen couldn\'t be shown.'**
  String get errorBuildMessage;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @offlineBannerMessage.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Some things may not load.'**
  String get offlineBannerMessage;

  /// No description provided for @leaveStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get leaveStartDate;

  /// No description provided for @leaveType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get leaveType;

  /// No description provided for @teamBoardTitle.
  ///
  /// In en, this message translates to:
  /// **'Team today'**
  String get teamBoardTitle;

  /// No description provided for @usersSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name or email'**
  String get usersSearchHint;

  /// No description provided for @profileChangePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get profileChangePhoto;

  /// No description provided for @momentTimeJustNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get momentTimeJustNow;

  /// No description provided for @momentTimeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get momentTimeYesterday;

  /// No description provided for @momentTimeSeconds.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 second ago} other{{count} seconds ago}}'**
  String momentTimeSeconds(int count);

  /// No description provided for @momentTimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute ago} other{{count} minutes ago}}'**
  String momentTimeMinutes(int count);

  /// No description provided for @momentTimeHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour ago} other{{count} hours ago}}'**
  String momentTimeHours(int count);

  /// No description provided for @momentTimeDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String momentTimeDays(int count);

  /// No description provided for @eventDurationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String eventDurationMinutes(int count);

  /// No description provided for @eventDurationHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String eventDurationHours(int count);

  /// No description provided for @filtersTooltip.
  ///
  /// In en, this message translates to:
  /// **'Sort & filter'**
  String get filtersTooltip;

  /// No description provided for @filterRemoveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove {label}'**
  String filterRemoveTooltip(String label);

  /// No description provided for @mediaDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get mediaDownload;

  /// No description provided for @mediaDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download this media.'**
  String get mediaDownloadFailed;

  /// No description provided for @mediaOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open this attachment.'**
  String get mediaOpenFailed;

  /// No description provided for @itemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get itemsTitle;

  /// No description provided for @itemsNew.
  ///
  /// In en, this message translates to:
  /// **'New item'**
  String get itemsNew;

  /// No description provided for @itemsEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get itemsEdit;

  /// No description provided for @itemsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search items'**
  String get itemsSearch;

  /// No description provided for @itemsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get itemsEmpty;

  /// No description provided for @itemsRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get itemsRetry;

  /// No description provided for @itemsName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get itemsName;

  /// No description provided for @itemsDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get itemsDescription;

  /// No description provided for @itemsStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get itemsStatus;

  /// No description provided for @itemsActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get itemsActive;

  /// No description provided for @itemsArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get itemsArchived;

  /// No description provided for @itemsAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get itemsAll;

  /// No description provided for @itemsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get itemsSave;

  /// No description provided for @itemsCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get itemsCancel;

  /// No description provided for @itemsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get itemsDelete;

  /// No description provided for @itemsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this item?'**
  String get itemsDeleteConfirm;

  /// No description provided for @itemsNameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a name between 1 and 120 characters'**
  String get itemsNameInvalid;

  /// No description provided for @itemsDescriptionInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use at most 2000 characters'**
  String get itemsDescriptionInvalid;

  /// No description provided for @itemsError.
  ///
  /// In en, this message translates to:
  /// **'Could not complete this request. Please try again.'**
  String get itemsError;

  /// No description provided for @itemsConflict.
  ///
  /// In en, this message translates to:
  /// **'An item with this name already exists.'**
  String get itemsConflict;

  /// No description provided for @itemsMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get itemsMore;

  /// No description provided for @appearanceSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get appearanceSystem;

  /// No description provided for @appearanceLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get appearanceLight;

  /// No description provided for @appearanceDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get appearanceDark;

  /// No description provided for @catalogTitle.
  ///
  /// In en, this message translates to:
  /// **'Component catalog'**
  String get catalogTitle;

  /// No description provided for @catalogActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get catalogActions;

  /// No description provided for @catalogInputs.
  ///
  /// In en, this message translates to:
  /// **'Inputs'**
  String get catalogInputs;

  /// No description provided for @catalogSelection.
  ///
  /// In en, this message translates to:
  /// **'Selection'**
  String get catalogSelection;

  /// No description provided for @catalogSurfaces.
  ///
  /// In en, this message translates to:
  /// **'Surfaces'**
  String get catalogSurfaces;

  /// No description provided for @catalogNavigation.
  ///
  /// In en, this message translates to:
  /// **'Navigation'**
  String get catalogNavigation;

  /// No description provided for @catalogOverlays.
  ///
  /// In en, this message translates to:
  /// **'Overlays'**
  String get catalogOverlays;

  /// No description provided for @catalogFeedback.
  ///
  /// In en, this message translates to:
  /// **'Feedback'**
  String get catalogFeedback;

  /// No description provided for @catalogLists.
  ///
  /// In en, this message translates to:
  /// **'Lists and tables'**
  String get catalogLists;

  /// No description provided for @catalogRadius.
  ///
  /// In en, this message translates to:
  /// **'Corner radius'**
  String get catalogRadius;

  /// No description provided for @catalogBorder.
  ///
  /// In en, this message translates to:
  /// **'Border width'**
  String get catalogBorder;

  /// No description provided for @catalogDensity.
  ///
  /// In en, this message translates to:
  /// **'Density'**
  String get catalogDensity;

  /// No description provided for @catalogTextScale.
  ///
  /// In en, this message translates to:
  /// **'Text scale'**
  String get catalogTextScale;

  /// No description provided for @catalogRtl.
  ///
  /// In en, this message translates to:
  /// **'Right to left'**
  String get catalogRtl;

  /// No description provided for @catalogReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduce motion'**
  String get catalogReducedMotion;

  /// No description provided for @catalogLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get catalogLoading;

  /// No description provided for @catalogSample.
  ///
  /// In en, this message translates to:
  /// **'Example'**
  String get catalogSample;

  /// No description provided for @catalogDialog.
  ///
  /// In en, this message translates to:
  /// **'Open dialog'**
  String get catalogDialog;

  /// No description provided for @catalogSheet.
  ///
  /// In en, this message translates to:
  /// **'Open sheet'**
  String get catalogSheet;

  /// No description provided for @catalogSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Show message'**
  String get catalogSnackbar;

  /// No description provided for @catalogDate.
  ///
  /// In en, this message translates to:
  /// **'Choose date'**
  String get catalogDate;

  /// No description provided for @catalogTime.
  ///
  /// In en, this message translates to:
  /// **'Choose time'**
  String get catalogTime;

  /// No description provided for @catalogRange.
  ///
  /// In en, this message translates to:
  /// **'Choose date range'**
  String get catalogRange;

  /// No description provided for @catalogTooltip.
  ///
  /// In en, this message translates to:
  /// **'Helpful information'**
  String get catalogTooltip;

  /// No description provided for @authDemoNotice.
  ///
  /// In en, this message translates to:
  /// **'Demo authentication only. Use admin@example.com or viewer@example.com with demo1234.'**
  String get authDemoNotice;

  /// No description provided for @itemsForbidden.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to change items.'**
  String get itemsForbidden;

  /// No description provided for @catalogApi.
  ///
  /// In en, this message translates to:
  /// **'API scenarios'**
  String get catalogApi;

  /// No description provided for @catalogDelay.
  ///
  /// In en, this message translates to:
  /// **'Delay (milliseconds)'**
  String get catalogDelay;

  /// No description provided for @itemsFieldInvalid.
  ///
  /// In en, this message translates to:
  /// **'The server could not accept this value.'**
  String get itemsFieldInvalid;

  /// No description provided for @scrollToTop.
  ///
  /// In en, this message translates to:
  /// **'Scroll to top'**
  String get scrollToTop;

  /// No description provided for @catalogMotion.
  ///
  /// In en, this message translates to:
  /// **'Motion'**
  String get catalogMotion;

  /// No description provided for @catalogMotionHelp.
  ///
  /// In en, this message translates to:
  /// **'Build your own spring, value and entrance animations with the shared motion engine. Reduced motion skips the animation.'**
  String get catalogMotionHelp;

  /// No description provided for @catalogAnimate.
  ///
  /// In en, this message translates to:
  /// **'Animate'**
  String get catalogAnimate;

  /// No description provided for @unsavedChangesTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get unsavedChangesTitle;

  /// No description provided for @unsavedChangesMessage.
  ///
  /// In en, this message translates to:
  /// **'You have unsaved changes. If you leave now, they will be lost.'**
  String get unsavedChangesMessage;

  /// No description provided for @unsavedChangesDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get unsavedChangesDiscard;

  /// No description provided for @routeNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get routeNotFoundTitle;

  /// No description provided for @routeNotFoundAction.
  ///
  /// In en, this message translates to:
  /// **'Go home'**
  String get routeNotFoundAction;

  /// No description provided for @loginSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Sign in again to continue.'**
  String get loginSessionExpired;

  /// No description provided for @commonDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get commonDismiss;

  /// No description provided for @settingsSignedInOffline.
  ///
  /// In en, this message translates to:
  /// **'Signed in. Your account details will load when you\'re back online.'**
  String get settingsSignedInOffline;

  /// No description provided for @settingsDevExpireAccess.
  ///
  /// In en, this message translates to:
  /// **'Dev: expire access token'**
  String get settingsDevExpireAccess;

  /// No description provided for @settingsDevExpireSession.
  ///
  /// In en, this message translates to:
  /// **'Dev: expire whole session'**
  String get settingsDevExpireSession;

  /// No description provided for @appGateUpdateRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get appGateUpdateRequiredTitle;

  /// No description provided for @appGateUpdateRequiredMessage.
  ///
  /// In en, this message translates to:
  /// **'This version is no longer supported. Update to keep using the app.'**
  String get appGateUpdateRequiredMessage;

  /// No description provided for @appGateUpdateRequiredNoStore.
  ///
  /// In en, this message translates to:
  /// **'This version is no longer supported. Update from your app store to keep using the app.'**
  String get appGateUpdateRequiredNoStore;

  /// No description provided for @appGateUpdateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get appGateUpdateAvailableTitle;

  /// No description provided for @appGateUpdateAvailableMessage.
  ///
  /// In en, this message translates to:
  /// **'A newer version is ready with the latest fixes and improvements.'**
  String get appGateUpdateAvailableMessage;

  /// No description provided for @appGateUpdateAvailableNoStore.
  ///
  /// In en, this message translates to:
  /// **'A newer version is ready. Update from your app store.'**
  String get appGateUpdateAvailableNoStore;

  /// No description provided for @appGateUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get appGateUpdate;

  /// No description provided for @appGateLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get appGateLater;

  /// No description provided for @appGateMaintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Under maintenance'**
  String get appGateMaintenanceTitle;

  /// No description provided for @appGateMaintenanceMessage.
  ///
  /// In en, this message translates to:
  /// **'We\'re doing some work. Please try again shortly.'**
  String get appGateMaintenanceMessage;

  /// No description provided for @appGateResetDemo.
  ///
  /// In en, this message translates to:
  /// **'Dev: reset demo'**
  String get appGateResetDemo;

  /// No description provided for @errorMaintenanceMessage.
  ///
  /// In en, this message translates to:
  /// **'The service is updating. Please try again in a moment.'**
  String get errorMaintenanceMessage;

  /// Error view text when a pinned server's certificate does not match (possible interception).
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect securely. If you\'re on public or work Wi-Fi, try another network.'**
  String get errorInsecureConnection;

  /// The installed app version and build number in Settings.
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({build})'**
  String settingsVersion(String version, String build);

  /// No description provided for @settingsVersionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Version unavailable'**
  String get settingsVersionUnknown;

  /// No description provided for @settingsDevGate.
  ///
  /// In en, this message translates to:
  /// **'Dev: simulate app gate'**
  String get settingsDevGate;

  /// No description provided for @settingsDevGateNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get settingsDevGateNormal;

  /// No description provided for @settingsDevGateUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get settingsDevGateUpdateAvailable;

  /// No description provided for @settingsDevGateForceUpdate.
  ///
  /// In en, this message translates to:
  /// **'Force update'**
  String get settingsDevGateForceUpdate;

  /// No description provided for @settingsDevGateMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get settingsDevGateMaintenance;

  /// Mock-only Settings switch that makes every request fail as if the backend could not be reached, to show the offline banner.
  ///
  /// In en, this message translates to:
  /// **'Dev: simulate unreachable backend'**
  String get settingsDevUnreachable;

  /// Settings switch for analytics consent. Shown only when analytics is enabled.
  ///
  /// In en, this message translates to:
  /// **'Share usage data'**
  String get settingsShareUsage;

  /// Explanation under the Share usage data switch.
  ///
  /// In en, this message translates to:
  /// **'Usage statistics (never your name or email) help improve the app.'**
  String get settingsShareUsageHint;

  /// Settings row that opens the app's store listing so the user can leave a rating.
  ///
  /// In en, this message translates to:
  /// **'Rate this app'**
  String get settingsRateApp;

  /// Mock-only Settings switch that makes the demo remote config hide the Items list's New item button.
  ///
  /// In en, this message translates to:
  /// **'Dev: remote config hides New item'**
  String get settingsDevRemoteConfig;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ms', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ms':
      return AppLocalizationsMs();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
