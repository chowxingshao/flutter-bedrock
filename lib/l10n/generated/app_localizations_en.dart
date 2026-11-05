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
  String get tabHome => 'Home';

  @override
  String get tabSettings => 'Settings';

  @override
  String get homeWelcome => 'Welcome to Flutter Bedrock';

  @override
  String get homeWelcomeSubtitle =>
      'Edit lib/app/screens/home_screen.dart to get started.';

  @override
  String get homeViewExample => 'View example feature';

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
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get attendanceAdjustClockIn => 'Clock-in time';

  @override
  String get attendanceScheduleStart => 'Start';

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
}
