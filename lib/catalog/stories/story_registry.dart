import 'package:flutter_bedrock/catalog/stories/actions/app_button_story.dart';
import 'package:flutter_bedrock/catalog/stories/actions/app_floating_action_button_story.dart';
import 'package:flutter_bedrock/catalog/stories/actions/app_icon_button_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_banner_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_build_error_view_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_empty_state_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_error_view_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_list_skeleton_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_loading_indicator_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_offline_banner_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_progress_indicator_story.dart';
import 'package:flutter_bedrock/catalog/stories/feedback/app_saved_data_banner_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_autocomplete_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_calendar_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_date_picker_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_date_time_picker_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_dropdown_field_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_field_label_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_search_bar_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_text_area_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_text_field_story.dart';
import 'package:flutter_bedrock/catalog/stories/inputs/app_time_picker_story.dart';
import 'package:flutter_bedrock/catalog/stories/lists/app_async_view_story.dart';
import 'package:flutter_bedrock/catalog/stories/lists/app_list_tile_story.dart';
import 'package:flutter_bedrock/catalog/stories/lists/app_list_view_story.dart';
import 'package:flutter_bedrock/catalog/stories/lists/app_paginated_table_story.dart';
import 'package:flutter_bedrock/catalog/stories/lists/app_refreshable_center_story.dart';
import 'package:flutter_bedrock/catalog/stories/lists/app_table_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_content_transition_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_count_up_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_expand_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_pop_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_pressable_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_pulse_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_reveal_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_shake_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_swap_story.dart';
import 'package:flutter_bedrock/catalog/stories/motion/app_text_hero_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_app_bar_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_bottom_navigation_bar_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_navigation_bar_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_navigation_drawer_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_navigation_rail_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_scaffold_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_tabs_story.dart';
import 'package:flutter_bedrock/catalog/stories/overlays/app_confirm_dialog_story.dart';
import 'package:flutter_bedrock/catalog/stories/overlays/app_custom_dialog_story.dart';
import 'package:flutter_bedrock/catalog/stories/overlays/app_menu_story.dart';
import 'package:flutter_bedrock/catalog/stories/overlays/app_modal_blur_story.dart';
import 'package:flutter_bedrock/catalog/stories/overlays/app_tooltip_story.dart';
import 'package:flutter_bedrock/catalog/stories/selection/app_checkbox_story.dart';
import 'package:flutter_bedrock/catalog/stories/selection/app_chip_story.dart';
import 'package:flutter_bedrock/catalog/stories/selection/app_choice_chips_story.dart';
import 'package:flutter_bedrock/catalog/stories/selection/app_filter_chip_story.dart';
import 'package:flutter_bedrock/catalog/stories/selection/app_radio_group_story.dart';
import 'package:flutter_bedrock/catalog/stories/selection/app_segmented_button_story.dart';
import 'package:flutter_bedrock/catalog/stories/selection/app_slider_story.dart';
import 'package:flutter_bedrock/catalog/stories/selection/app_switch_story.dart';
import 'package:flutter_bedrock/catalog/stories/surfaces/app_avatar_story.dart';
import 'package:flutter_bedrock/catalog/stories/surfaces/app_badge_story.dart';
import 'package:flutter_bedrock/catalog/stories/surfaces/app_card_story.dart';
import 'package:flutter_bedrock/catalog/stories/surfaces/app_divider_story.dart';
import 'package:flutter_bedrock/catalog/stories/surfaces/app_expansion_tile_story.dart';
import 'package:flutter_bedrock/catalog/stories/surfaces/app_icon_story.dart';
import 'package:flutter_bedrock/catalog/stories/surfaces/app_icon_with_container_story.dart';
import 'package:flutter_bedrock/catalog/story.dart';

/// Every story the catalog shows. `dart run tool/generate.dart component`
/// adds new entries above the anchor; never delete or rename it (CLAUDE.md).
final List<WidgetStory> catalogStories = [
  appAppBarStory,
  appAsyncViewStory,
  appAutocompleteStory,
  appAvatarStory,
  appBadgeStory,
  appBannerStory,
  appBottomNavigationBarStory,
  appBuildErrorViewStory,
  appButtonStory,
  appCalendarStory,
  appCardStory,
  appCheckboxStory,
  appChipStory,
  appChoiceChipsStory,
  appConfirmDialogStory,
  appContentTransitionStory,
  appCountUpStory,
  appCustomDialogStory,
  appDatePickerStory,
  appDateTimePickerStory,
  appDividerStory,
  appDropdownFieldStory,
  appEmptyStateStory,
  appErrorViewStory,
  appExpandStory,
  appExpansionTileStory,
  appFieldLabelStory,
  appFilterChipStory,
  appFloatingActionButtonStory,
  appIconButtonStory,
  appIconStory,
  appIconWithContainerStory,
  appListSkeletonStory,
  appListTileStory,
  appListViewStory,
  appLoadingIndicatorStory,
  appMenuStory,
  appModalBlurStory,
  appNavigationBarStory,
  appNavigationDrawerStory,
  appNavigationRailStory,
  appOfflineBannerStory,
  appPaginatedTableStory,
  appPopStory,
  appPressableStory,
  appProgressIndicatorStory,
  appPulseStory,
  appRadioGroupStory,
  appRefreshableCenterStory,
  appRevealStory,
  appSavedDataBannerStory,
  appScaffoldStory,
  appSearchBarStory,
  appSegmentedButtonStory,
  appShakeStory,
  appSliderStory,
  appSwitchStory,
  appSwapStory,
  appTableStory,
  appTabsStory,
  appTextAreaStory,
  appTextFieldStory,
  appTextHeroStory,
  appTimePickerStory,
  appTooltipStory,
  // bedrock:anchor catalog-stories
];
