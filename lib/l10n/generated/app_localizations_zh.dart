// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => '应用模板';

  @override
  String get tabHome => '主页';

  @override
  String get tabSettings => '设置';

  @override
  String get homeWelcome => '欢迎使用应用模板';

  @override
  String get homeWelcomeSubtitle => '编辑 lib/app/screens/home_screen.dart 开始使用。';

  @override
  String get homeViewExample => '查看示例功能';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsTheme => '主题';

  @override
  String get settingsFont => '字体';

  @override
  String get settingsLanguage => '语言';

  @override
  String get settingsLogoutConfirm => '确定要退出登录吗？';

  @override
  String get logout => '退出登录';

  @override
  String get fontSystemDefault => '系统默认';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get languageEnglish => '英文';

  @override
  String get languageMalay => '马来文';

  @override
  String get languageChinese => '中文';

  @override
  String get loginWelcomeBack => '登录您的账户';

  @override
  String get loginWelcomeSubtitle => '登录以继续。';

  @override
  String get loginEmail => '电子邮箱';

  @override
  String get loginEmailHelper => '您注册的邮箱';

  @override
  String get loginEmailRequired => '请输入电子邮箱';

  @override
  String get loginPassword => '密码';

  @override
  String get loginPasswordRequired => '请输入密码';

  @override
  String get loginForgotPassword => '忘记密码？';

  @override
  String get loginSignIn => '登录';

  @override
  String get loginUseBiometric => '使用生物识别登录';

  @override
  String get loginBiometricNoCredentials => '请先使用密码登录一次以启用生物识别登录。';

  @override
  String get loginBiometricUnavailable => '此设备不支持生物识别登录。';

  @override
  String get biometricReason => '验证以登录';

  @override
  String get forgotTitle => '忘记密码';

  @override
  String get forgotSubtitle => '输入您的电子邮箱，我们将发送重置代码';

  @override
  String get forgotEmailHelper => '我们会将重置代码发送到这里';

  @override
  String get forgotSend => '发送重置代码';

  @override
  String get authBackToLogin => '返回登录';

  @override
  String get otpTitle => '验证您的电子邮箱';

  @override
  String get otpSubtitle => '输入发送到您电子邮箱的 6 位数代码';

  @override
  String get otpVerify => '验证';

  @override
  String get otpResendCode => '重新发送代码';

  @override
  String otpResendIn(String seconds) {
    return '在 ${seconds}s 后重新发送代码';
  }

  @override
  String get otpSent => '一次性密码已成功发送';

  @override
  String get resetTitle => '重置密码';

  @override
  String get resetSubtitle => '输入邮件中的代码和新密码';

  @override
  String get resetNewPassword => '新密码';

  @override
  String get resetNewPasswordHelper => '至少 8 个字符';

  @override
  String get resetConfirmPassword => '确认密码';

  @override
  String get resetConfirmHelper => '再次输入您的新密码';

  @override
  String get resetSubmit => '重置密码';

  @override
  String get resetSuccess => '密码已更新，请登录。';

  @override
  String get validatorRequired => '此字段为必填项';

  @override
  String get validatorPasswordTooShort => '密码至少需要 8 个字符';

  @override
  String get validatorPasswordsDoNotMatch => '两次输入的密码不一致';

  @override
  String get exitAppPrompt => '再次滑动以关闭应用';

  @override
  String get actionClear => '清除';

  @override
  String get actionClose => '关闭';

  @override
  String get actionConfirm => '确认';

  @override
  String get actionRetry => '重试';

  @override
  String get errorGeneric => '出了点问题，请重试。';

  @override
  String get errorTitle => '出了点问题';

  @override
  String get attendanceAdjustClockIn => '上班时间';

  @override
  String get attendanceScheduleStart => '开始';

  @override
  String get leaveAttachmentsLabel => '附件（选填）';

  @override
  String get leaveStartDate => '开始日期';

  @override
  String get leaveType => '类型';

  @override
  String get teamBoardTitle => '今日团队';

  @override
  String get usersSearchHint => '按姓名或邮箱搜索';

  @override
  String get chatGifTooltip => 'GIF';

  @override
  String get chatEmojiEmpty => '未找到表情符号';

  @override
  String get chatEmojiSearchHint => '搜索表情符号';

  @override
  String get chatEmojiTooltip => '表情符号';

  @override
  String get profileChangePhoto => '更换照片';

  @override
  String get momentTimeJustNow => '刚刚';

  @override
  String get momentTimeYesterday => '昨天';

  @override
  String momentTimeSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 秒前',
    );
    return '$_temp0';
  }

  @override
  String momentTimeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟前',
    );
    return '$_temp0';
  }

  @override
  String momentTimeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时前',
    );
    return '$_temp0';
  }

  @override
  String momentTimeDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天前',
    );
    return '$_temp0';
  }

  @override
  String eventDurationMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟',
    );
    return '$_temp0';
  }

  @override
  String eventDurationHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时',
    );
    return '$_temp0';
  }

  @override
  String get filtersTooltip => '排序与筛选';

  @override
  String filterRemoveTooltip(String label) {
    return '移除$label';
  }

  @override
  String get mediaDownload => '下载';

  @override
  String get mediaDownloadFailed => '无法下载此媒体。';

  @override
  String get mediaOpenFailed => '无法打开此附件。';

  @override
  String get mediaPickerEmpty => '尚未添加任何内容。';

  @override
  String mediaPickerRemove(String name) {
    return '移除$name';
  }
}
