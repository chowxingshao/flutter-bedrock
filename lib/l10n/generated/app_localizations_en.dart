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
  String get settingsFont => 'Font';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLogoutConfirm => 'Are you sure you want to sign out?';

  @override
  String get logout => 'Sign out';

  @override
  String get fontSystemDefault => 'System default';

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
  String get loginWelcomeSubtitle => 'Sign in to continue.';

  @override
  String get loginEmail => 'Email';

  @override
  String get loginEmailHelper => 'Your registered email';

  @override
  String get loginEmailRequired => 'Enter your email';

  @override
  String get loginPassword => 'Password';

  @override
  String get loginPasswordRequired => 'Enter your password';

  @override
  String get loginForgotPassword => 'Forgot password?';

  @override
  String get loginSignIn => 'Sign in';

  @override
  String get loginUseBiometric => 'Sign in with biometrics';

  @override
  String get loginBiometricNoCredentials =>
      'Sign in once with your password to enable biometric sign-in.';

  @override
  String get loginBiometricUnavailable =>
      'Biometric sign-in isn\'t available on this device.';

  @override
  String get biometricReason => 'Authenticate to sign in';

  @override
  String get forgotTitle => 'Forgot Password';

  @override
  String get forgotSubtitle => 'Enter your email and we\'ll send a reset code';

  @override
  String get forgotEmailHelper => 'We\'ll send a reset code here';

  @override
  String get forgotSend => 'Send reset code';

  @override
  String get authBackToLogin => 'Back to log in';

  @override
  String get otpTitle => 'Verify your email';

  @override
  String get otpSubtitle => 'Enter the 6-digit code sent to your email';

  @override
  String get otpVerify => 'Verify';

  @override
  String get otpResendCode => 'Resend code';

  @override
  String otpResendIn(String seconds) {
    return 'Resend code in ${seconds}s';
  }

  @override
  String get otpSent => 'OTP sent successfully';

  @override
  String get resetTitle => 'Reset Password';

  @override
  String get resetSubtitle =>
      'Enter the code from your email and a new password';

  @override
  String get resetNewPassword => 'New password';

  @override
  String get resetNewPasswordHelper => 'At least 8 characters';

  @override
  String get resetConfirmPassword => 'Confirm password';

  @override
  String get resetConfirmHelper => 'Re-enter your new password';

  @override
  String get resetSubmit => 'Reset password';

  @override
  String get resetSuccess => 'Password updated. Please sign in.';

  @override
  String get validatorRequired => 'This field is required';

  @override
  String get validatorPasswordTooShort =>
      'Password must be at least 8 characters';

  @override
  String get validatorPasswordsDoNotMatch => 'Passwords do not match';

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
  String get errorBuildMessage => 'This part of the screen couldn\'t be shown.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get offlineBannerMessage =>
      'You\'re offline. Some things may not load.';

  @override
  String get leaveAttachmentsLabel => 'Attachments (optional)';

  @override
  String get leaveStartDate => 'Start date';

  @override
  String get leaveType => 'Type';

  @override
  String get teamBoardTitle => 'Team today';

  @override
  String get usersSearchHint => 'Search by name or email';

  @override
  String get chatGifTooltip => 'GIFs';

  @override
  String get chatEmojiEmpty => 'No emoji found';

  @override
  String get chatEmojiSearchHint => 'Search emoji';

  @override
  String get chatEmojiTooltip => 'Emoji';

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
  String get mediaPickerEmpty => 'Nothing added yet.';

  @override
  String mediaPickerRemove(String name) {
    return 'Remove $name';
  }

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
  String get catalogDisabled => 'Disabled';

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
}
