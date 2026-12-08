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
  String get settingsLanguage => '语言';

  @override
  String get settingsLogoutConfirm => '确定要退出登录吗？';

  @override
  String get logout => '退出登录';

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
  String get loginEmail => '电子邮箱';

  @override
  String get loginEmailRequired => '请输入电子邮箱';

  @override
  String get loginPassword => '密码';

  @override
  String get loginPasswordRequired => '请输入密码';

  @override
  String get loginSignIn => '登录';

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
  String cachedDataNotice(String time) {
    return '正在显示 $time 保存的数据';
  }

  @override
  String get errorBuildMessage => '无法显示此部分内容。';

  @override
  String get errorGeneric => '出了点问题，请重试。';

  @override
  String get errorTitle => '出了点问题';

  @override
  String get offlineBannerMessage => '您已离线，部分内容可能无法加载。';

  @override
  String get leaveStartDate => '开始日期';

  @override
  String get leaveType => '类型';

  @override
  String get teamBoardTitle => '今日团队';

  @override
  String get usersSearchHint => '按姓名或邮箱搜索';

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

  @override
  String get loginSessionExpired => '您的会话已过期。请重新登录以继续。';

  @override
  String get commonDismiss => '关闭';

  @override
  String get settingsSignedInOffline => '已登录。恢复联网后将加载您的账户详情。';

  @override
  String get settingsDevExpireAccess => '开发:使访问令牌过期';

  @override
  String get settingsDevExpireSession => '开发:使整个会话过期';

  @override
  String get appGateUpdateRequiredTitle => '需要更新';

  @override
  String get appGateUpdateRequiredMessage => '此版本已不再受支持。请更新以继续使用本应用。';

  @override
  String get appGateUpdateRequiredNoStore => '此版本已不再受支持。请从应用商店更新以继续使用本应用。';

  @override
  String get appGateUpdateAvailableTitle => '有可用更新';

  @override
  String get appGateUpdateAvailableMessage => '新版本已就绪,包含最新的修复和改进。';

  @override
  String get appGateUpdateAvailableNoStore => '新版本已就绪。请从应用商店更新。';

  @override
  String get appGateUpdate => '更新';

  @override
  String get appGateLater => '稍后';

  @override
  String get appGateMaintenanceTitle => '维护中';

  @override
  String get appGateMaintenanceMessage => '我们正在进行维护,请稍后再试。';

  @override
  String get appGateResetDemo => '开发:重置演示';

  @override
  String get errorMaintenanceMessage => '服务正在更新,请稍后再试。';

  @override
  String get errorInsecureConnection => '无法建立安全连接。如果您正在使用公共或公司 Wi-Fi,请尝试其他网络。';

  @override
  String settingsVersion(String version, String build) {
    return '版本 $version ($build)';
  }

  @override
  String get settingsVersionUnknown => '版本信息不可用';

  @override
  String get settingsDevGate => '开发:模拟应用门控';

  @override
  String get settingsDevGateNormal => '正常';

  @override
  String get settingsDevGateUpdateAvailable => '有可用更新';

  @override
  String get settingsDevGateForceUpdate => '强制更新';

  @override
  String get settingsDevGateMaintenance => '维护';

  @override
  String get settingsDevUnreachable => '开发:模拟无法连接后端';

  @override
  String get settingsShareUsage => '共享使用数据';

  @override
  String get settingsShareUsageHint => '使用统计(绝不包含您的姓名或电子邮件)有助于改进应用。';

  @override
  String get settingsRateApp => '为此应用评分';

  @override
  String get settingsDevRemoteConfig => '开发:远程配置隐藏新建物品';
}
