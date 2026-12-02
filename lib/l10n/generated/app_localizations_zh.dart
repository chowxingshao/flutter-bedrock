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
  String get tabSettings => '设置';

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
  String get errorBuildMessage => '无法显示此部分内容。';

  @override
  String get errorGeneric => '出了点问题，请重试。';

  @override
  String get errorTitle => '出了点问题';

  @override
  String get offlineBannerMessage => '您已离线，部分内容可能无法加载。';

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

  @override
  String get itemsTitle => '物品';

  @override
  String get itemsNew => '新建物品';

  @override
  String get itemsEdit => '编辑物品';

  @override
  String get itemsSearch => '搜索物品';

  @override
  String get itemsEmpty => '暂无物品';

  @override
  String get itemsRetry => '重试';

  @override
  String get itemsName => '名称';

  @override
  String get itemsDescription => '描述';

  @override
  String get itemsStatus => '状态';

  @override
  String get itemsActive => '启用';

  @override
  String get itemsArchived => '已归档';

  @override
  String get itemsAll => '全部';

  @override
  String get itemsSave => '保存';

  @override
  String get itemsCancel => '取消';

  @override
  String get itemsDelete => '删除';

  @override
  String get itemsDeleteConfirm => '删除此物品？';

  @override
  String get itemsNameInvalid => '请输入1至120个字符的名称';

  @override
  String get itemsDescriptionInvalid => '请勿超过2000个字符';

  @override
  String get itemsError => '无法完成请求，请重试。';

  @override
  String get itemsConflict => '已存在同名物品。';

  @override
  String get itemsMore => '加载更多';

  @override
  String get appearanceSystem => '跟随系统';

  @override
  String get appearanceLight => '浅色';

  @override
  String get appearanceDark => '深色';

  @override
  String get catalogTitle => '组件目录';

  @override
  String get catalogActions => '操作';

  @override
  String get catalogInputs => '输入';

  @override
  String get catalogSelection => '选择';

  @override
  String get catalogSurfaces => '容器';

  @override
  String get catalogNavigation => '导航';

  @override
  String get catalogOverlays => '弹层';

  @override
  String get catalogFeedback => '反馈';

  @override
  String get catalogLists => '列表与表格';

  @override
  String get catalogRadius => '圆角';

  @override
  String get catalogBorder => '边框宽度';

  @override
  String get catalogDensity => '密度';

  @override
  String get catalogTextScale => '文字缩放';

  @override
  String get catalogRtl => '从右到左';

  @override
  String get catalogReducedMotion => '减少动态效果';

  @override
  String get catalogDisabled => '禁用';

  @override
  String get catalogLoading => '加载中';

  @override
  String get catalogSample => '示例';

  @override
  String get catalogDialog => '打开对话框';

  @override
  String get catalogSheet => '打开底部弹层';

  @override
  String get catalogSnackbar => '显示消息';

  @override
  String get catalogDate => '选择日期';

  @override
  String get catalogTime => '选择时间';

  @override
  String get catalogRange => '选择日期范围';

  @override
  String get catalogTooltip => '提示信息';

  @override
  String get authDemoNotice =>
      '仅用于演示。使用 admin@example.com 或 viewer@example.com，密码为 demo1234。';

  @override
  String get itemsForbidden => '您没有修改物品的权限。';

  @override
  String get catalogApi => 'API 场景';

  @override
  String get catalogDelay => '延迟（毫秒）';

  @override
  String get itemsFieldInvalid => '服务器无法接受此值。';

  @override
  String get scrollToTop => '滚动到顶部';

  @override
  String get catalogMotion => '动效';

  @override
  String get catalogMotionHelp => '使用共享动效引擎构建弹簧、数值和入场动画。减少动态效果模式会跳过动画。';

  @override
  String get catalogAnimate => '播放动画';

  @override
  String get unsavedChangesTitle => '放弃更改？';

  @override
  String get unsavedChangesMessage => '你有未保存的更改。现在离开，这些更改将会丢失。';

  @override
  String get unsavedChangesDiscard => '放弃';

  @override
  String get routeNotFoundTitle => '找不到页面';

  @override
  String get routeNotFoundAction => '返回首页';
}
