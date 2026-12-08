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
  String get settingsLanguage => 'Bahasa';

  @override
  String get settingsLogoutConfirm => 'Adakah anda pasti mahu log keluar?';

  @override
  String get logout => 'Log keluar';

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
  String get loginEmail => 'E-mel';

  @override
  String get loginEmailRequired => 'Masukkan e-mel anda';

  @override
  String get loginPassword => 'Kata laluan';

  @override
  String get loginPasswordRequired => 'Masukkan kata laluan anda';

  @override
  String get loginSignIn => 'Log masuk';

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
  String cachedDataNotice(String time) {
    return 'Memaparkan data tersimpan dari $time';
  }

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
  String get leaveStartDate => 'Tarikh mula';

  @override
  String get leaveType => 'Jenis';

  @override
  String get teamBoardTitle => 'Pasukan hari ini';

  @override
  String get usersSearchHint => 'Cari mengikut nama atau e-mel';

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

  @override
  String get loginSessionExpired =>
      'Sesi anda telah tamat. Log masuk semula untuk meneruskan.';

  @override
  String get commonDismiss => 'Tutup';

  @override
  String get settingsSignedInOffline =>
      'Telah log masuk. Butiran akaun anda akan dimuatkan apabila anda kembali dalam talian.';

  @override
  String get settingsDevExpireAccess => 'Dev: tamatkan token akses';

  @override
  String get settingsDevExpireSession => 'Dev: tamatkan seluruh sesi';

  @override
  String get appGateUpdateRequiredTitle => 'Kemas kini diperlukan';

  @override
  String get appGateUpdateRequiredMessage =>
      'Versi ini tidak lagi disokong. Kemas kini untuk terus menggunakan aplikasi.';

  @override
  String get appGateUpdateRequiredNoStore =>
      'Versi ini tidak lagi disokong. Kemas kini daripada gedung aplikasi anda untuk terus menggunakan aplikasi.';

  @override
  String get appGateUpdateAvailableTitle => 'Kemas kini tersedia';

  @override
  String get appGateUpdateAvailableMessage =>
      'Versi baharu sudah sedia dengan pembaikan dan penambahbaikan terkini.';

  @override
  String get appGateUpdateAvailableNoStore =>
      'Versi baharu sudah sedia. Kemas kini daripada gedung aplikasi anda.';

  @override
  String get appGateUpdate => 'Kemas kini';

  @override
  String get appGateLater => 'Nanti';

  @override
  String get appGateMaintenanceTitle => 'Dalam penyelenggaraan';

  @override
  String get appGateMaintenanceMessage =>
      'Kami sedang membuat sedikit kerja. Sila cuba lagi sebentar lagi.';

  @override
  String get appGateResetDemo => 'Dev: tetapkan semula demo';

  @override
  String get errorMaintenanceMessage =>
      'Perkhidmatan sedang dikemas kini. Sila cuba lagi sebentar lagi.';

  @override
  String get errorInsecureConnection =>
      'Tidak dapat menyambung dengan selamat. Jika anda menggunakan Wi-Fi awam atau pejabat, cuba rangkaian lain.';

  @override
  String settingsVersion(String version, String build) {
    return 'Versi $version ($build)';
  }

  @override
  String get settingsVersionUnknown => 'Versi tidak tersedia';

  @override
  String get settingsDevGate => 'Dev: simulasi get aplikasi';

  @override
  String get settingsDevGateNormal => 'Biasa';

  @override
  String get settingsDevGateUpdateAvailable => 'Kemas kini tersedia';

  @override
  String get settingsDevGateForceUpdate => 'Kemas kini wajib';

  @override
  String get settingsDevGateMaintenance => 'Penyelenggaraan';

  @override
  String get settingsDevUnreachable =>
      'Dev: simulasi pelayan tidak dapat dicapai';

  @override
  String get settingsShareUsage => 'Kongsi data penggunaan';

  @override
  String get settingsShareUsageHint =>
      'Statistik penggunaan (tidak sekali-kali nama atau e-mel anda) membantu menambah baik aplikasi.';

  @override
  String get settingsRateApp => 'Nilai aplikasi ini';

  @override
  String get settingsDevRemoteConfig =>
      'Dev: konfigurasi jauh sembunyikan Item baharu';
}
