import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:hugeicons/hugeicons.dart';

/// The app's semantic icon vocabulary — one name per UI **concept**, not per
/// Huge Icons glyph. Always reach for `AppIcons.*` here; a raw `HugeIcons.*`
/// glyph outside this file is banned by
/// `dart run tool/check_material_icons.dart`.
///
/// Naming rules:
/// * concept never glyph (`close`, not `cancel01`)
/// * verb for actions (`edit`, `add`, `send`)
/// * noun for objects
/// * adjective for states (`pending`, `declined`)
/// * an entry that shares its glyph with another semantic name carries a
///   trailing `// shares glyph with <name>` note, so the merge reads as
///   deliberate rather than an oversight
///
/// Sections are fixed order: Navigation & chrome · Core actions · Status &
/// feedback · Media · File kinds · People & identity.
///
/// Add semantic names here as your application grows. Changing the icon set
/// should not require editing feature screens.
abstract final class AppIcons {
  // ---------------------------------------------------------------------
  // Navigation & chrome
  // ---------------------------------------------------------------------

  static const AppIconData home = AppGlyphData(HugeIcons.strokeRoundedHome01);
  static const AppIconData settings = AppGlyphData(
    HugeIcons.strokeRoundedSettings01,
  );

  /// Developer tools (the dev/staging debug drawer).
  static const AppIconData debug = AppGlyphData(HugeIcons.strokeRoundedBug01);
  static const AppIconData calendar = AppGlyphData(
    HugeIcons.strokeRoundedCalendar03,
  );
  static const AppIconData chat = AppGlyphData(
    HugeIcons.strokeRoundedBubbleChat,
  );
  static const AppIconData profile = AppGlyphData(
    HugeIcons.strokeRoundedUserCircle,
  );
  static const AppIconData back = AppGlyphData(
    HugeIcons.strokeRoundedArrowLeft02,
  );
  static const AppIconData forward = AppGlyphData(
    HugeIcons.strokeRoundedArrowRight01,
  );
  static const AppIconData menu = AppGlyphData(
    HugeIcons.strokeRoundedDashboardSquare02,
  );

  static const AppIconData moreOptions = AppGlyphData(
    HugeIcons.strokeRoundedMoreVertical,
  );

  /// Dismiss a transient element: sheet/dialog close, remove an attached
  /// file/media chip, clear typed search text, clear a picked date/filter.
  // shares glyph with cancel, declined
  static const AppIconData close = AppGlyphData(
    HugeIcons.strokeRoundedCancel01,
  );

  /// The one explicit "Cancel this" menu item for a real business action —
  /// not just a dismiss.
  // shares glyph with close, declined
  static const AppIconData cancel = AppGlyphData(
    HugeIcons.strokeRoundedCancel01,
  );

  // ---------------------------------------------------------------------
  // Core actions
  // ---------------------------------------------------------------------

  static const AppIconData edit = AppGlyphData(HugeIcons.strokeRoundedEdit02);

  /// "New chat" / "new X" — composing something new, not editing existing
  /// content. Deliberately a different glyph from [edit].
  static const AppIconData compose = AppGlyphData(
    HugeIcons.strokeRoundedPencilEdit02,
  );

  static const AppIconData add = AppGlyphData(HugeIcons.strokeRoundedAdd01);
  static const AppIconData delete = AppGlyphData(
    HugeIcons.strokeRoundedDelete02,
  );
  static const AppIconData send = AppGlyphData(HugeIcons.strokeRoundedSent);
  static const AppIconData refresh = AppGlyphData(
    HugeIcons.strokeRoundedRefresh,
  );
  static const AppIconData search = AppGlyphData(
    HugeIcons.strokeRoundedSearch01,
  );
  static const AppIconData filter = AppGlyphData(
    HugeIcons.strokeRoundedFilterHorizontal,
  );
  static const AppIconData download = AppGlyphData(
    HugeIcons.strokeRoundedDownload04,
  );
  static const AppIconData copy = AppGlyphData(HugeIcons.strokeRoundedCopy01);
  static const AppIconData share = AppGlyphData(HugeIcons.strokeRoundedShare08);

  /// Reply to a message. Deliberately not merged into [back].
  static const AppIconData reply = AppGlyphData(
    HugeIcons.strokeRoundedArrowTurnBackward,
  );

  static const AppIconData link = AppGlyphData(HugeIcons.strokeRoundedLink01);
  static const AppIconData tag = AppGlyphData(HugeIcons.strokeRoundedTag01);
  static const AppIconData dragHandle = AppGlyphData(
    HugeIcons.strokeRoundedDragDropVertical,
  );
  static const AppIconData reorder = AppGlyphData(
    HugeIcons.strokeRoundedSorting01,
  );
  static const AppIconData multiSelect = AppGlyphData(
    HugeIcons.strokeRoundedGridView,
  );

  /// Toggle bulk-selection mode on a list.
  static const AppIconData selectMultiple = AppGlyphData(
    HugeIcons.strokeRoundedCheckList,
  );

  static const AppIconData transfer = AppGlyphData(
    HugeIcons.strokeRoundedArrowDataTransferHorizontal,
  );
  static const AppIconData restore = AppGlyphData(
    HugeIcons.strokeRoundedDatabaseRestore,
  );
  static const AppIconData qrCode = AppGlyphData(HugeIcons.strokeRoundedQrCode);
  static const AppIconData computer = AppGlyphData(
    HugeIcons.strokeRoundedComputer,
  );
  static const AppIconData phone = AppGlyphData(
    HugeIcons.strokeRoundedSmartPhone01,
  );
  static const AppIconData keyboard = AppGlyphData(
    HugeIcons.strokeRoundedKeyboard,
  );
  static const AppIconData emoji = AppGlyphData(HugeIcons.strokeRoundedSmile);
  static const AppIconData clearHistory = AppGlyphData(
    HugeIcons.strokeRoundedEraser01,
  );
  static const AppIconData theme = AppGlyphData(
    HugeIcons.strokeRoundedPaintBoard,
  );
  static const AppIconData language = AppGlyphData(
    HugeIcons.strokeRoundedTranslate,
  );
  static const AppIconData themeColor = AppGlyphData(
    HugeIcons.strokeRoundedColors,
  );
  static const AppIconData font = AppGlyphData(
    HugeIcons.strokeRoundedTextFont,
  );

  /// Generic "remove this row" affordance (e.g. a dynamic form list).
  // shares glyph with priorityMedium (dropped)
  static const AppIconData removeRow = AppGlyphData(
    HugeIcons.strokeRoundedRemove01,
  );

  /// Generic upward chevron (scroll-to-top, expand).
  static const AppIconData up = AppGlyphData(HugeIcons.strokeRoundedArrowUp01);

  /// Generic downward chevron (collapse).
  static const AppIconData down = AppGlyphData(
    HugeIcons.strokeRoundedArrowDown01,
  );

  /// Generic clock glyph for a time/duration field.
  static const AppIconData time = AppGlyphData(HugeIcons.strokeRoundedClock01);

  static const AppIconData dateSubmitted = AppGlyphData(
    HugeIcons.strokeRoundedCalendarAdd01,
  );
  static const AppIconData recurringEdit = AppGlyphData(
    HugeIcons.strokeRoundedCalendarSetting01,
  );

  /// Recurring-event indicator. Deliberately not merged into [refresh].
  static const AppIconData recurrence = AppGlyphData(
    HugeIcons.strokeRoundedRepeat,
  );

  static const AppIconData hide = AppGlyphData(HugeIcons.strokeRoundedViewOff);
  static const AppIconData view = AppGlyphData(HugeIcons.strokeRoundedView);

  // ---------------------------------------------------------------------
  // Status & feedback
  // ---------------------------------------------------------------------

  static const AppIconData success = AppGlyphData(
    HugeIcons.strokeRoundedCheckmarkCircle02,
  );

  // shares glyph with warning
  static const AppIconData error = AppGlyphData(
    HugeIcons.strokeRoundedAlertCircle,
  );

  /// Destructive-confirm dialog badge — unified onto the same red-alert
  /// glyph as [error] rather than its own one-off token.
  // shares glyph with error
  static const AppIconData warning = AppGlyphData(
    HugeIcons.strokeRoundedAlertCircle,
  );

  static const AppIconData info = AppGlyphData(
    HugeIcons.strokeRoundedInformationCircle,
  );

  /// No network connection (the offline banner).
  static const AppIconData offline = AppGlyphData(
    HugeIcons.strokeRoundedWifiDisconnected01,
  );
  static const AppIconData help = AppGlyphData(
    HugeIcons.strokeRoundedHelpCircle,
  );

  /// Generic "pending / awaiting action" status.
  // shares glyph with time, history
  static const AppIconData pending = AppGlyphData(
    HugeIcons.strokeRoundedClock01,
  );

  /// Generic "declined / rejected" status.
  // shares glyph with close, cancel
  static const AppIconData declined = AppGlyphData(
    HugeIcons.strokeRoundedCancel01,
  );

  /// Generic confirm/selected checkmark.
  // shares glyph with seen
  static const AppIconData check = AppGlyphData(HugeIcons.strokeRoundedTick02);

  /// Chat-style message "read" tick, paired with [delivered].
  // shares glyph with check
  static const AppIconData seen = AppGlyphData(HugeIcons.strokeRoundedTick02);

  /// Chat-style message "delivered" tick — deliberately kept distinct from
  /// [seen]; merging makes both states render identically.
  static const AppIconData delivered = AppGlyphData(
    HugeIcons.strokeRoundedTickDouble01,
  );

  static const AppIconData readAll = AppGlyphData(
    HugeIcons.strokeRoundedTickDouble02,
  );

  /// Broken/unavailable image placeholder. Deliberately not merged into
  /// [AppIcons.photo].
  static const AppIconData imageMissing = AppGlyphData(
    HugeIcons.strokeRoundedImageNotFound01,
  );

  /// Viewing historical records.
  // shares glyph with time, pending
  static const AppIconData history = AppGlyphData(
    HugeIcons.strokeRoundedClock01,
  );

  static const AppIconData lock = AppGlyphData(HugeIcons.strokeRoundedLock);

  /// A workflow's current-stage info row.
  static const AppIconData stage = AppGlyphData(
    HugeIcons.strokeRoundedGitBranch,
  );

  // ---------------------------------------------------------------------
  // Media
  // ---------------------------------------------------------------------

  /// Generic video glyph (attachment preview, camera-roll pick, video call).
  // shares glyph with fileVideo
  static const AppIconData video = AppGlyphData(HugeIcons.strokeRoundedVideo01);

  static const AppIconData videoOff = AppGlyphData(
    HugeIcons.strokeRoundedVideoOff,
  );

  /// Play badge on a video preview/thumbnail.
  static const AppIconData play = AppGlyphData(
    HugeIcons.strokeRoundedPlayCircle,
  );

  /// Generic photo glyph (media-picker gallery option, image fallback).
  // shares glyph with fileImage
  static const AppIconData photo = AppGlyphData(HugeIcons.strokeRoundedImage02);

  static const AppIconData camera = AppGlyphData(
    HugeIcons.strokeRoundedCamera01,
  );
  static const AppIconData crop = AppGlyphData(HugeIcons.strokeRoundedCrop);
  static const AppIconData trim = AppGlyphData(
    HugeIcons.strokeRoundedScissor01,
  );
  static const AppIconData mute = AppGlyphData(
    HugeIcons.strokeRoundedVolumeMute02,
  );
  static const AppIconData volume = AppGlyphData(
    HugeIcons.strokeRoundedVolumeHigh,
  );
  static const AppIconData attachment = AppGlyphData(
    HugeIcons.strokeRoundedAttachment01,
  );
  static const AppIconData comment = AppGlyphData(
    HugeIcons.strokeRoundedComment01,
  );

  /// Heart/like button (post/comment reactions).
  static const AppIconData like = AppGlyphData(
    HugeIcons.strokeRoundedFavourite,
  );

  // ---------------------------------------------------------------------
  // File kinds
  // ---------------------------------------------------------------------

  static const AppIconData file = AppGlyphData(HugeIcons.strokeRoundedFile01);
  static const AppIconData filePdf = AppGlyphData(HugeIcons.strokeRoundedPdf01);
  static const AppIconData fileDoc = AppGlyphData(HugeIcons.strokeRoundedDoc01);
  static const AppIconData fileXls = AppGlyphData(HugeIcons.strokeRoundedXls01);
  static const AppIconData filePpt = AppGlyphData(HugeIcons.strokeRoundedPpt01);
  static const AppIconData fileCsv = AppGlyphData(HugeIcons.strokeRoundedCsv01);
  static const AppIconData fileTxt = AppGlyphData(HugeIcons.strokeRoundedTxt01);

  // shares glyph with photo
  static const AppIconData fileImage = AppGlyphData(
    HugeIcons.strokeRoundedImage02,
  );

  // shares glyph with video
  static const AppIconData fileVideo = AppGlyphData(
    HugeIcons.strokeRoundedVideo01,
  );

  static const AppIconData fileAudio = AppGlyphData(
    HugeIcons.strokeRoundedMp301,
  );
  static const AppIconData fileArchive = AppGlyphData(
    HugeIcons.strokeRoundedZip01,
  );

  // ---------------------------------------------------------------------
  // People & identity
  // ---------------------------------------------------------------------

  /// Generic "a group of people" glyph.
  // shares glyph with participants, groupChat
  static const AppIconData group = AppGlyphData(
    HugeIcons.strokeRoundedUserGroup,
  );

  /// Manage/invite participants.
  // shares glyph with group, groupChat
  static const AppIconData participants = AppGlyphData(
    HugeIcons.strokeRoundedUserGroup,
  );

  /// "This is a group conversation" indicator.
  // shares glyph with group, participants
  static const AppIconData groupChat = AppGlyphData(
    HugeIcons.strokeRoundedUserGroup,
  );

  /// "Who this item is assigned to."
  static const AppIconData assignee = AppGlyphData(HugeIcons.strokeRoundedUser);

  static const AppIconData reporter = AppGlyphData(
    HugeIcons.strokeRoundedUserStory,
  );

  /// Re-enable a disabled user account.
  static const AppIconData userEnable = AppGlyphData(
    HugeIcons.strokeRoundedUserCheck01,
  );

  static const AppIconData userDisable = AppGlyphData(
    HugeIcons.strokeRoundedUserBlock01,
  );
  static const AppIconData addUser = AppGlyphData(
    HugeIcons.strokeRoundedUserAdd01,
  );
  static const AppIconData removeUser = AppGlyphData(
    HugeIcons.strokeRoundedUserRemove01,
  );
  static const AppIconData faceId = AppGlyphData(HugeIcons.strokeRoundedFaceId);
  static const AppIconData fingerprint = AppGlyphData(
    HugeIcons.strokeRoundedFingerPrint,
  );
  static const AppIconData call = AppGlyphData(HugeIcons.strokeRoundedCall);
  static const AppIconData mail = AppGlyphData(HugeIcons.strokeRoundedMail01);

  /// Sign out of the app.
  static const AppIconData signOut = AppGlyphData(
    HugeIcons.strokeRoundedLogout01,
  );

  static const AppIconData notification = AppGlyphData(
    HugeIcons.strokeRoundedNotification01,
  );
}
