// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Malay (`ms`).
class AppLocalizationsMs extends AppLocalizations {
  AppLocalizationsMs([String locale = 'ms']) : super(locale);

  @override
  String get appTitle => 'Templat Aplikasi';

  @override
  String get tabSettings => 'Tetapan';

  @override
  String get settingsTitle => 'Tetapan';

  @override
  String get settingsTheme => 'Tema';

  @override
  String get settingsFont => 'Fon';

  @override
  String get settingsLanguage => 'Bahasa';

  @override
  String get settingsLogoutConfirm => 'Adakah anda pasti mahu log keluar?';

  @override
  String get logout => 'Log keluar';

  @override
  String get fontSystemDefault => 'Lalai sistem';

  @override
  String get languageSystem => 'Lalai sistem';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageMalay => 'Bahasa Malaysia';

  @override
  String get languageChinese => 'Cina';

  @override
  String get loginWelcomeBack => 'Log masuk ke akaun anda';

  @override
  String get loginWelcomeSubtitle => 'Log masuk untuk teruskan.';

  @override
  String get loginEmail => 'E-mel';

  @override
  String get loginEmailHelper => 'E-mel berdaftar anda';

  @override
  String get loginEmailRequired => 'Masukkan e-mel anda';

  @override
  String get loginPassword => 'Kata laluan';

  @override
  String get loginPasswordRequired => 'Masukkan kata laluan anda';

  @override
  String get loginForgotPassword => 'Lupa kata laluan?';

  @override
  String get loginSignIn => 'Log masuk';

  @override
  String get loginUseBiometric => 'Log masuk dengan biometrik';

  @override
  String get loginBiometricNoCredentials =>
      'Log masuk sekali dengan kata laluan anda untuk mengaktifkan log masuk biometrik.';

  @override
  String get loginBiometricUnavailable =>
      'Log masuk biometrik tidak tersedia pada peranti ini.';

  @override
  String get biometricReason => 'Sahkan untuk log masuk';

  @override
  String get forgotTitle => 'Lupa Kata Laluan';

  @override
  String get forgotSubtitle =>
      'Masukkan e-mel anda dan kami akan hantar kod tetapan semula';

  @override
  String get forgotEmailHelper => 'Kami akan hantar kod tetapan semula ke sini';

  @override
  String get forgotSend => 'Hantar kod tetapan semula';

  @override
  String get authBackToLogin => 'Kembali ke log masuk';

  @override
  String get otpTitle => 'Sahkan e-mel anda';

  @override
  String get otpSubtitle => 'Masukkan kod 6 digit yang dihantar ke e-mel anda';

  @override
  String get otpVerify => 'Sahkan';

  @override
  String get otpResendCode => 'Hantar semula kod';

  @override
  String otpResendIn(String seconds) {
    return 'Hantar semula kod dalam ${seconds}s';
  }

  @override
  String get otpSent => 'OTP dihantar dengan berjaya';

  @override
  String get resetTitle => 'Tetapkan Semula Kata Laluan';

  @override
  String get resetSubtitle =>
      'Masukkan kod dari e-mel anda dan kata laluan baharu';

  @override
  String get resetNewPassword => 'Kata laluan baharu';

  @override
  String get resetNewPasswordHelper => 'Sekurang-kurangnya 8 aksara';

  @override
  String get resetConfirmPassword => 'Sahkan kata laluan';

  @override
  String get resetConfirmHelper => 'Masukkan semula kata laluan baharu anda';

  @override
  String get resetSubmit => 'Tetapkan semula kata laluan';

  @override
  String get resetSuccess => 'Kata laluan dikemas kini. Sila log masuk.';

  @override
  String get validatorRequired => 'Medan ini diperlukan';

  @override
  String get validatorPasswordTooShort =>
      'Kata laluan mesti sekurang-kurangnya 8 aksara';

  @override
  String get validatorPasswordsDoNotMatch => 'Kata laluan tidak sepadan';

  @override
  String get exitAppPrompt => 'Leret sekali lagi untuk menutup aplikasi';

  @override
  String get actionClear => 'Kosongkan';

  @override
  String get actionClose => 'Tutup';

  @override
  String get actionConfirm => 'Sahkan';

  @override
  String get actionRetry => 'Cuba semula';

  @override
  String get errorBuildMessage => 'Bahagian skrin ini tidak dapat dipaparkan.';

  @override
  String get errorGeneric => 'Sesuatu telah berlaku. Sila cuba lagi.';

  @override
  String get errorTitle => 'Sesuatu telah berlaku';

  @override
  String get offlineBannerMessage =>
      'Anda di luar talian. Sesetengah kandungan mungkin tidak dimuatkan.';

  @override
  String get leaveAttachmentsLabel => 'Lampiran (pilihan)';

  @override
  String get leaveStartDate => 'Tarikh mula';

  @override
  String get leaveType => 'Jenis';

  @override
  String get teamBoardTitle => 'Pasukan hari ini';

  @override
  String get usersSearchHint => 'Cari mengikut nama atau e-mel';

  @override
  String get chatGifTooltip => 'GIF';

  @override
  String get chatEmojiEmpty => 'Tiada emoji dijumpai';

  @override
  String get chatEmojiSearchHint => 'Cari emoji';

  @override
  String get chatEmojiTooltip => 'Emoji';

  @override
  String get profileChangePhoto => 'Tukar foto';

  @override
  String get momentTimeJustNow => 'Sebentar tadi';

  @override
  String get momentTimeYesterday => 'Semalam';

  @override
  String momentTimeSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saat lalu',
    );
    return '$_temp0';
  }

  @override
  String momentTimeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minit lalu',
    );
    return '$_temp0';
  }

  @override
  String momentTimeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jam lalu',
    );
    return '$_temp0';
  }

  @override
  String momentTimeDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hari lalu',
    );
    return '$_temp0';
  }

  @override
  String eventDurationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minit',
    );
    return '$_temp0';
  }

  @override
  String eventDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jam',
    );
    return '$_temp0';
  }

  @override
  String get filtersTooltip => 'Susun & tapis';

  @override
  String filterRemoveTooltip(String label) {
    return 'Alih keluar $label';
  }

  @override
  String get mediaDownload => 'Muat turun';

  @override
  String get mediaDownloadFailed => 'Tidak dapat memuat turun media ini.';

  @override
  String get mediaOpenFailed => 'Tidak dapat membuka lampiran ini.';

  @override
  String get mediaPickerEmpty => 'Tiada apa-apa ditambah lagi.';

  @override
  String mediaPickerRemove(String name) {
    return 'Alih keluar $name';
  }

  @override
  String get itemsTitle => 'Item';

  @override
  String get itemsNew => 'Item baharu';

  @override
  String get itemsEdit => 'Edit item';

  @override
  String get itemsSearch => 'Cari item';

  @override
  String get itemsEmpty => 'Belum ada item';

  @override
  String get itemsRetry => 'Cuba lagi';

  @override
  String get itemsName => 'Nama';

  @override
  String get itemsDescription => 'Penerangan';

  @override
  String get itemsStatus => 'Status';

  @override
  String get itemsActive => 'Aktif';

  @override
  String get itemsArchived => 'Diarkibkan';

  @override
  String get itemsAll => 'Semua';

  @override
  String get itemsSave => 'Simpan';

  @override
  String get itemsCancel => 'Batal';

  @override
  String get itemsDelete => 'Padam';

  @override
  String get itemsDeleteConfirm => 'Padam item ini?';

  @override
  String get itemsNameInvalid => 'Masukkan nama antara 1 hingga 120 aksara';

  @override
  String get itemsDescriptionInvalid => 'Gunakan paling banyak 2000 aksara';

  @override
  String get itemsError =>
      'Permintaan tidak dapat diselesaikan. Sila cuba lagi.';

  @override
  String get itemsConflict => 'Item dengan nama ini sudah wujud.';

  @override
  String get itemsMore => 'Muat lagi';

  @override
  String get appearanceSystem => 'Sistem';

  @override
  String get appearanceLight => 'Cerah';

  @override
  String get appearanceDark => 'Gelap';

  @override
  String get catalogTitle => 'Katalog komponen';

  @override
  String get catalogActions => 'Tindakan';

  @override
  String get catalogInputs => 'Input';

  @override
  String get catalogSelection => 'Pilihan';

  @override
  String get catalogSurfaces => 'Permukaan';

  @override
  String get catalogNavigation => 'Navigasi';

  @override
  String get catalogOverlays => 'Dialog dan helaian';

  @override
  String get catalogFeedback => 'Maklum balas';

  @override
  String get catalogLists => 'Senarai dan jadual';

  @override
  String get catalogRadius => 'Jejari sudut';

  @override
  String get catalogBorder => 'Lebar sempadan';

  @override
  String get catalogDensity => 'Kepadatan';

  @override
  String get catalogTextScale => 'Skala teks';

  @override
  String get catalogRtl => 'Kanan ke kiri';

  @override
  String get catalogReducedMotion => 'Kurangkan gerakan';

  @override
  String get catalogDisabled => 'Dilumpuhkan';

  @override
  String get catalogLoading => 'Memuatkan';

  @override
  String get catalogSample => 'Contoh';

  @override
  String get catalogDialog => 'Buka dialog';

  @override
  String get catalogSheet => 'Buka helaian';

  @override
  String get catalogSnackbar => 'Papar mesej';

  @override
  String get catalogDate => 'Pilih tarikh';

  @override
  String get catalogTime => 'Pilih masa';

  @override
  String get catalogRange => 'Pilih julat tarikh';

  @override
  String get catalogTooltip => 'Maklumat berguna';

  @override
  String get authDemoNotice =>
      'Pengesahan demo sahaja. Gunakan admin@example.com atau viewer@example.com dengan demo1234.';

  @override
  String get itemsForbidden =>
      'Anda tidak mempunyai kebenaran untuk mengubah item.';

  @override
  String get catalogApi => 'Senario API';

  @override
  String get catalogDelay => 'Lengah (milisaat)';

  @override
  String get itemsFieldInvalid => 'Pelayan tidak dapat menerima nilai ini.';

  @override
  String get scrollToTop => 'Tatal ke atas';

  @override
  String get catalogMotion => 'Gerakan';

  @override
  String get catalogMotionHelp =>
      'Bina animasi spring, nilai dan kemunculan dengan enjin gerakan dikongsi. Mod kurang gerakan melangkau animasi.';

  @override
  String get catalogAnimate => 'Animasikan';

  @override
  String get unsavedChangesTitle => 'Buang perubahan?';

  @override
  String get unsavedChangesMessage =>
      'Anda mempunyai perubahan yang belum disimpan. Jika anda keluar sekarang, perubahan itu akan hilang.';

  @override
  String get unsavedChangesDiscard => 'Buang';

  @override
  String get routeNotFoundTitle => 'Halaman tidak ditemui';

  @override
  String get routeNotFoundAction => 'Ke laman utama';
}
