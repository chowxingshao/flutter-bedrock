import 'package:flutter_bedrock/catalog/stories/actions/app_button_story.dart';
import 'package:flutter_bedrock/catalog/stories/actions/app_floating_action_button_story.dart';
import 'package:flutter_bedrock/catalog/stories/actions/app_icon_button_story.dart';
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
import 'package:flutter_bedrock/catalog/stories/navigation/app_app_bar_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_bottom_navigation_bar_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_navigation_bar_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_navigation_drawer_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_navigation_rail_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_scaffold_story.dart';
import 'package:flutter_bedrock/catalog/stories/navigation/app_tabs_story.dart';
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
  appAutocompleteStory,
  appAvatarStory,
  appBadgeStory,
  appBottomNavigationBarStory,
  appButtonStory,
  appCalendarStory,
  appCardStory,
  appCheckboxStory,
  appChipStory,
  appChoiceChipsStory,
  appDatePickerStory,
  appDateTimePickerStory,
  appDividerStory,
  appDropdownFieldStory,
  appExpansionTileStory,
  appFieldLabelStory,
  appFilterChipStory,
  appFloatingActionButtonStory,
  appIconButtonStory,
  appIconStory,
  appIconWithContainerStory,
  appNavigationBarStory,
  appNavigationDrawerStory,
  appNavigationRailStory,
  appRadioGroupStory,
  appScaffoldStory,
  appSearchBarStory,
  appSegmentedButtonStory,
  appSliderStory,
  appSwitchStory,
  appTabsStory,
  appTextAreaStory,
  appTextFieldStory,
  appTimePickerStory,
  // bedrock:anchor catalog-stories
];
