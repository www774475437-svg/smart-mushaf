// The app's marks, drawn in the open Apple-style set (cupertino_icons, MIT) wherever it has the shape.
// Each keeps the name it had, so every screen takes the new look at once; the few shapes the set
// lacks (a mosque, a cup) stay as they were. A mark that turned with the reading direction still does.
// ignore_for_file: constant_identifier_names, non_constant_identifier_names
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter/material.dart' hide Icon;
import 'package:flutter/material.dart' as m show Icon;
import 'package:flutter/services.dart' show rootBundle;

class Sf {
  Sf._();
  static const String _f = 'CupertinoIcons';
  static const String _p = 'cupertino_icons';

  static const IconData ac_unit_rounded = IconData(0xf7e7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf516']); // cup:snow
  static const IconData access_time_filled_rounded = IconData(0xf403, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf519']); // cup:clock_fill
  static const IconData access_time_rounded = IconData(0xf4be, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf51a']); // cup:clock
  static const IconData account_circle_outlined = IconData(0xf419, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kee35']); // cup:person_crop_circle
  static const IconData account_circle_rounded = IconData(0xf74d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf522']); // cup:person_crop_circle_fill
  static const IconData account_tree_outlined = IconData(0xf79c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kee36']); // cup:rectangle_3_offgrid
  static const IconData add_alarm_rounded = IconData(0xf4d5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf527']); // cup:alarm
  static const IconData add_circle_outline_rounded = IconData(0xf48a, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf52c']); // cup:add_circled
  static const IconData add_circle_rounded = IconData(0xf48b, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf52d']); // cup:add_circled_solid
  static const IconData add_photo_alternate_outlined = IconData(0xf767, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kee48']); // cup:photo
  static const IconData add_rounded = IconData(0xf489, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf537']); // cup:add
  static const IconData add_task_rounded = IconData(0xf3fe, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf539']); // cup:checkmark_circle
  static const IconData admin_panel_settings_outlined = IconData(0xf6fe, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kee53']); // cup:lock_shield
  static const IconData all_inclusive_rounded = IconData(0xf449, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf55c']); // cup:infinite
  static const IconData android_rounded = Icons.android_rounded;
  static const IconData apple = Icons.apple;
  static const IconData apps_rounded = IconData(0xf807, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf56d']); // cup:square_grid_3x2_fill
  static const IconData arrow_back_rounded = IconData(0xf4fd, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf572'], matchTextDirection: true); // cup:arrow_left
  static const IconData arrow_downward_rounded = IconData(0xf35d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf575']); // cup:arrow_down
  static const IconData arrow_forward_rounded = IconData(0xf50a, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf57a'], matchTextDirection: true); // cup:arrow_right
  static const IconData arrow_upward_rounded = IconData(0xf366, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf57e']); // cup:arrow_up
  static const IconData article_outlined = IconData(0xf638, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kee93']); // cup:doc_text
  static const IconData article_rounded = IconData(0xf639, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf580']); // cup:doc_text_fill
  static const IconData assignment_turned_in_rounded = IconData(0xf8d3, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf588']); // cup:doc_checkmark_fill
  static const IconData auto_graph_rounded = IconData(0xf8e2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf59b']); // cup:graph_square_fill
  static const IconData auto_stories_outlined = IconData(0xf3e7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['keeaf']); // cup:book
  static const IconData auto_stories_rounded = IconData(0xf3e8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf59c']); // cup:book_fill
  static const IconData back_hand_rounded = IconData(0xf6b2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf02df']); // cup:hand_raised_fill
  static const IconData backup_rounded = IconData(0xf8c7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5a3']); // cup:cloud_upload_fill
  static const IconData badge_outlined = IconData(0xf753, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['keeb8']); // cup:person_crop_rectangle
  static const IconData bar_chart_rounded = IconData(0xf5c6, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5a9']); // cup:chart_bar_fill
  static const IconData block_rounded = IconData(0xf727, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5be']); // cup:nosign
  static const IconData bookmark_added_rounded = IconData(0xf3ea, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5ce']); // cup:bookmark_fill
  static const IconData bookmark_border_rounded = IconData(0xf3e9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5cf']); // cup:bookmark
  static const IconData bookmark_outline_rounded = IconData(0xf3e9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5cf']); // cup:bookmark
  static const IconData bookmark_remove_rounded = IconData(0xf3e9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5d0']); // cup:bookmark
  static const IconData bookmark_rounded = IconData(0xf3ea, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5d1']); // cup:bookmark_fill
  static const IconData bookmarks_outlined = IconData(0xf3e9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['keee5']); // cup:bookmark
  static const IconData bookmarks_rounded = IconData(0xf3ea, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5d2']); // cup:bookmark_fill
  static const IconData brightness_auto_rounded = IconData(0xf5f0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf5e8']); // cup:circle_lefthalf_fill
  static const IconData calendar_month_rounded = IconData(0xf5b0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf06c8']); // cup:calendar
  static const IconData call_outlined = IconData(0xf4b8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kef1a']); // cup:phone
  static const IconData call_rounded = IconData(0xf4b9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf608']); // cup:phone_fill
  static const IconData campaign_outlined = IconData(0xf7eb, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kef27']); // cup:speaker_2
  static const IconData campaign_rounded = IconData(0xf7ec, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf614']); // cup:speaker_2_fill
  static const IconData cancel_rounded = IconData(0xf36e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf616']); // cup:xmark_circle_fill
  static const IconData card_giftcard_rounded = IconData(0xf689, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf61a']); // cup:gift
  static const IconData celebration_rounded = IconData(0xf68c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf625']); // cup:gift_fill
  static const IconData check_box_outline_blank_rounded = IconData(0xf7f8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf632']); // cup:square
  static const IconData check_box_rounded = IconData(0xf5d0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf633']); // cup:checkmark_square_fill
  static const IconData check_circle_outline_rounded = IconData(0xf3fe, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf634']); // cup:checkmark_circle
  static const IconData check_circle_rounded = IconData(0xf3ff, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf635']); // cup:checkmark_circle_fill
  static const IconData pie_chart_rounded = IconData(0xf5c8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf009a']); // cup:chart_pie_fill
  static const IconData check_rounded = IconData(0xf8c1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf636']); // cup:checkmark_alt
  static const IconData chevron_left_rounded = IconData(0xf3d2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf63a'], matchTextDirection: true); // cup:chevron_left
  static const IconData chevron_right_rounded = IconData(0xf3d3, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf63b'], matchTextDirection: true); // cup:chevron_right
  static const IconData chrome_reader_mode_outlined = IconData(0xf3e7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kef51']); // cup:book
  static const IconData circle = IconData(0xf400, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['ke163']); // cup:circle_fill
  static const IconData circle_outlined = IconData(0xf401, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kef53']); // cup:circle
  static const IconData close = IconData(0xf404, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['ke16a']); // cup:xmark
  static const IconData close_rounded = IconData(0xf404, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf647']); // cup:xmark
  static const IconData cloud_done_outlined = IconData(0xf8c2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kef5f']); // cup:checkmark_alt_circle
  static const IconData cloud_done_rounded = IconData(0xf8c3, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf64c']); // cup:checkmark_alt_circle_fill
  static const IconData cloud_download_outlined = IconData(0xf8c4, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kef60']); // cup:cloud_download
  static const IconData cloud_download_rounded = IconData(0xf8c5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf64d']); // cup:cloud_download_fill
  static const IconData cloud_upload_rounded = IconData(0xf8c7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf651']); // cup:cloud_upload_fill
  static const IconData collections_bookmark_rounded = IconData(0xf3e8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf656']); // cup:book_fill
  static const IconData compare_arrows_rounded = IconData(0xf50b, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf65d']); // cup:arrow_right_arrow_left
  static const IconData copy_rounded = IconData(0xf634, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf66c']); // cup:doc_on_doc
  static const IconData create_new_folder_outlined = IconData(0xf678, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kef8c']); // cup:folder_badge_plus
  static const IconData crop_square_rounded = IconData(0xf7f8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf68a']); // cup:square
  static const IconData dark_mode_rounded = IconData(0xf719, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf68c']); // cup:moon_fill
  static const IconData dashboard_customize_outlined = IconData(0xf804, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kefa0']); // cup:square_grid_2x2
  static const IconData delete_outline_rounded = IconData(0xf4c4, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf696']); // cup:trash
  static const IconData difference_rounded = IconData(0xf635, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0307']); // cup:doc_on_doc_fill
  static const IconData directions_car_rounded = IconData(0xf36f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf6b3']); // cup:car_fill
  static const IconData directions_rounded = IconData(0xf51e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf6b7']); // cup:arrow_turn_up_right
  static const IconData download_for_offline_outlined = IconData(0xf4eb, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['keff1']); // cup:arrow_down_circle
  static const IconData download_for_offline_rounded = IconData(0xf4ec, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf6de']); // cup:arrow_down_circle_fill
  static const IconData download_rounded = IconData(0xf4fb, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf6df']); // cup:arrow_down_to_line
  static const IconData drag_handle_rounded = IconData(0xf6e1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf6e2']); // cup:line_horizontal_3
  static const IconData draw_outlined = IconData(0xf73d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf05ed']); // cup:pencil_outline
  static const IconData edit_note_rounded = IconData(0xf417, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf030f']); // cup:square_pencil
  static const IconData edit_outlined = IconData(0xf37e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00d']); // cup:pencil
  static const IconData edit_rounded = IconData(0xf37e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf6fb']); // cup:pencil
  static const IconData emoji_events_outlined = Icons.emoji_events_outlined;
  static const IconData emoji_events_rounded = Icons.emoji_events_rounded;
  static const IconData error_outline_rounded = IconData(0xf658, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf712']); // cup:exclamationmark_circle
  static const IconData error_rounded = IconData(0xf659, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf713']); // cup:exclamationmark_circle_fill
  static const IconData event_available_outlined = IconData(0xf5b2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf02c']); // cup:calendar_badge_plus
  static const IconData event_available_rounded = IconData(0xf5b2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf719']); // cup:calendar_badge_plus
  static const IconData event_repeat_rounded = IconData(0xf5b2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0314']); // cup:calendar_badge_plus
  static const IconData event_rounded = IconData(0xf5b0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf71c']); // cup:calendar
  static const IconData expand_more_rounded = IconData(0xf5d5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf720']); // cup:chevron_down
  static const IconData fact_check_outlined = IconData(0xf5c9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf045']); // cup:checkmark_rectangle
  static const IconData fact_check_rounded = IconData(0xf5ca, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf732']); // cup:checkmark_rectangle_fill
  static const IconData family_restroom_rounded = IconData(0xf741, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf733']); // cup:person_2_fill
  static const IconData fast_forward_rounded = IconData(0xf683, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf734']); // cup:forward_fill
  static const IconData fast_rewind_rounded = IconData(0xf57c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf735']); // cup:backward_fill
  static const IconData fiber_manual_record_rounded = IconData(0xf400, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf741']); // cup:circle_fill
  static const IconData fiber_new_rounded = Icons.fiber_new_rounded;
  static const IconData first_page_rounded = IconData(0xf5da, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf765'], matchTextDirection: true); // cup:chevron_left_2
  static const IconData flag_outlined = IconData(0xf42c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf07b']); // cup:flag
  static const IconData flag_rounded = IconData(0xf66f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf768']); // cup:flag_fill
  static const IconData folder_outlined = IconData(0xf434, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf091']); // cup:folder
  static const IconData format_color_reset_rounded = IconData(0xf8d8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf78c']); // cup:drop
  static const IconData format_list_bulleted_rounded = IconData(0xf6e8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf792'], matchTextDirection: true); // cup:list_bullet
  static const IconData format_list_numbered_rtl_rounded = IconData(0xf6ed, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf794']); // cup:list_number_rtl
  static const IconData format_quote_rounded = IconData(0xf796, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf796']); // cup:quote_bubble_fill
  static const IconData format_size_rounded = IconData(0xf861, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf798']); // cup:textformat_size
  static const IconData forum_outlined = IconData(0xf5a4, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0b0']); // cup:bubble_left_bubble_right
  static const IconData g_mobiledata_rounded = Icons.g_mobiledata_rounded;
  static const IconData gavel_rounded = IconData(0xf6aa, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7ad']); // cup:hammer_fill
  static const IconData gpp_bad_outlined = IconData(0xf7d2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0c6']); // cup:shield_slash
  static const IconData grade_outlined = IconData(0xf81f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0cc']); // cup:star
  static const IconData graphic_eq_rounded = IconData(0xf894, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7bd']); // cup:waveform
  static const IconData grid_view_rounded = IconData(0xf805, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7c4']); // cup:square_grid_2x2_fill
  static const IconData group_add_rounded = IconData(0xf741, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7c5']); // cup:person_2_fill
  static const IconData groups_rounded = IconData(0xf47c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7c8']); // cup:person_3_fill
  static const IconData headphones_rounded = IconData(0xf6bb, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7da']); // cup:headphones
  static const IconData headset_mic_rounded = IconData(0xf6bb, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7db']); // cup:headphones
  static const IconData hearing_rounded = IconData(0xf642, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7e1']); // cup:ear
  static const IconData help_outline_rounded = IconData(0xf78f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7e4'], matchTextDirection: true); // cup:question_circle
  static const IconData history_edu_rounded = IconData(0xf73d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7ee']); // cup:pencil_outline
  static const IconData history_rounded = IconData(0xf4be, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf7ef']); // cup:clock
  static const IconData how_to_reg_rounded = IconData(0xf748, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf804']); // cup:person_crop_circle_badge_checkmark
  static const IconData image_outlined = IconData(0xf767, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf120']); // cup:photo
  static const IconData info_outline_rounded = IconData(0xf44c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf815']); // cup:info_circle
  static const IconData info_rounded = IconData(0xf6cf, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf816']); // cup:info_circle_fill
  static const IconData inventory_2_outlined = IconData(0xf4e1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf134']); // cup:archivebox
  static const IconData ios_share_rounded = IconData(0xf4ca, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf826']); // cup:share
  static const IconData keyboard_arrow_down_rounded = IconData(0xf5d5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf82b']); // cup:chevron_down
  static const IconData keyboard_arrow_up_rounded = IconData(0xf5e5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf82e']); // cup:chevron_up
  static const IconData keyboard_double_arrow_down_rounded = IconData(0xf5d5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0346']); // cup:chevron_down
  static const IconData keyboard_double_arrow_left_rounded = IconData(0xf5da, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0347']); // cup:chevron_left_2
  static const IconData keyboard_double_arrow_right_rounded = IconData(0xf5e0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0348']); // cup:chevron_right_2
  static const IconData keyboard_double_arrow_up_rounded = IconData(0xf5e5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0349']); // cup:chevron_up
  static const IconData language_rounded = IconData(0xf68d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf83f']); // cup:globe
  static const IconData last_page_rounded = IconData(0xf5e0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf844'], matchTextDirection: true); // cup:chevron_right_2
  static const IconData layers_rounded = IconData(0xf81a, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf847']); // cup:square_stack_3d_up_fill
  static const IconData library_add_rounded = IconData(0xf7bc, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf84f']); // cup:rectangle_stack_fill_badge_plus
  static const IconData library_books_rounded = IconData(0xf81d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf850']); // cup:square_stack_fill
  static const IconData light_mode_outlined = IconData(0xf4b6, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf162']); // cup:sun_max
  static const IconData light_mode_rounded = IconData(0xf4b7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf852']); // cup:sun_max_fill
  static const IconData lightbulb_outline_rounded = IconData(0xf6dd, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf854']); // cup:lightbulb
  static const IconData lightbulb_rounded = IconData(0xf6de, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf855']); // cup:lightbulb_fill
  static const IconData link_rounded = IconData(0xf6e5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf85a']); // cup:link
  static const IconData local_fire_department_outlined = IconData(0xf672, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf17a']); // cup:flame
  static const IconData local_fire_department_rounded = IconData(0xf673, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf86b']); // cup:flame_fill
  static const IconData local_library_rounded = IconData(0xf3e8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf872']); // cup:book_fill
  static const IconData location_city_rounded = IconData(0xf8b5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf881']); // cup:building_2_fill
  static const IconData location_on_rounded = IconData(0xf456, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf884']); // cup:location_solid
  static const IconData lock_open_rounded = IconData(0xf6fb, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf887']); // cup:lock_open_fill
  static const IconData lock_outline_rounded = IconData(0xf4c8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf888']); // cup:lock
  static const IconData lock_rounded = IconData(0xf4c9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf889']); // cup:lock_fill
  static const IconData login_rounded = IconData(0xf90e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf88a']); // cup:square_arrow_right
  static const IconData mail_outline_rounded = IconData(0xf422, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf89b']); // cup:mail
  static const IconData manage_search_rounded = IconData(0xf4a5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf89f']); // cup:search
  static const IconData mark_email_unread_outlined = IconData(0xf649, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf1b6']); // cup:envelope_badge
  static const IconData menu_book_outlined = IconData(0xf3e7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf1c2']); // cup:book
  static const IconData menu_book_rounded = IconData(0xf3e8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8b4']); // cup:book_fill
  static const IconData menu_rounded = IconData(0xf6e1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8b6']); // cup:line_horizontal_3
  static const IconData mic_none_rounded = IconData(0xf460, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8bb']); // cup:mic
  static const IconData mic_rounded = IconData(0xf461, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8bd']); // cup:mic_fill
  static const IconData military_tech_outlined = IconData(0xf7c4, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf1cd']); // cup:rosette
  static const IconData military_tech_rounded = IconData(0xf7c4, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8bf']); // cup:rosette
  static const IconData more_horiz_rounded = IconData(0xf46a, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8d9']); // cup:ellipsis
  static const IconData mosque_rounded = Icons.mosque_rounded;
  static const IconData movie_creation_rounded = IconData(0xf66c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8e5']); // cup:film_fill
  static const IconData my_location_rounded = IconData(0xf6ef, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8f0']); // cup:location_circle
  static const IconData near_me_rounded = IconData(0xf6f1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf8f8']); // cup:location_fill
  static const IconData new_releases_outlined = IconData(0xf5ae, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf20e']); // cup:burst
  static const IconData nightlight_round = IconData(0xf719, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['ke42f']); // cup:moon_fill
  static const IconData nights_stay_rounded = IconData(0xf719, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['ke42f']); // cup:moon_fill — the moon alone, without stars, everywhere
  static const IconData notification_important_outlined = IconData(0xf58a, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf233']); // cup:bell_circle
  static const IconData notifications_active_rounded = IconData(0xf3e2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0026']); // cup:bell_fill
  static const IconData notifications_none_rounded = IconData(0xf3e1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0027']); // cup:bell
  static const IconData notifications_off_outlined = IconData(0xf58c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf236']); // cup:bell_slash
  static const IconData offline_bolt_rounded = IconData(0xf597, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf002b']); // cup:bolt_circle_fill
  static const IconData palette_outlined = IconData(0xf72e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf24f']); // cup:paintbrush
  static const IconData palette_rounded = IconData(0xf72f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0041']); // cup:paintbrush_fill
  static const IconData paste_rounded = IconData(0xf632, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf66f']); // cup:doc_on_clipboard
  static const IconData pause_circle_outline_rounded = IconData(0xf736, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0053']); // cup:pause_circle
  static const IconData pause_rounded = IconData(0xf478, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0056']); // cup:pause_fill
  static const IconData payments_rounded = IconData(0xf617, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0058']); // cup:creditcard_fill
  static const IconData people_outline_rounded = IconData(0xf740, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf005d']); // cup:person_2
  static const IconData percent_rounded = IconData(0xf73f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf035e']); // cup:percent
  static const IconData person_add_alt_1_rounded = IconData(0xf480, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0067']); // cup:person_badge_plus_fill
  static const IconData person_add_alt_rounded = IconData(0xf480, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0068']); // cup:person_badge_plus_fill
  static const IconData person_outline_rounded = IconData(0xf47d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf006c']); // cup:person
  static const IconData person_remove_alt_1_outlined = IconData(0xf744, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf27e']); // cup:person_badge_minus
  static const IconData person_remove_outlined = IconData(0xf744, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf27f']); // cup:person_badge_minus
  static const IconData person_rounded = IconData(0xf47e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0071']); // cup:person_fill
  static const IconData person_search_outlined = IconData(0xf419, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf280']); // cup:person_crop_circle
  static const IconData person_search_rounded = IconData(0xf419, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0072']); // cup:person_crop_circle
  static const IconData phone_iphone_rounded = IconData(0xf8cf, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf007f']); // cup:device_phone_portrait
  static const IconData photo_camera_rounded = IconData(0xf3f6, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf008d']); // cup:camera_fill
  static const IconData photo_library_outlined = IconData(0xf76a, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf29d']); // cup:photo_on_rectangle
  static const IconData picture_as_pdf_outlined = IconData(0xf637, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf2a4']); // cup:doc_richtext
  static const IconData pin_drop_outlined = IconData(0xf705, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf2a9']); // cup:map_pin
  static const IconData pin_outlined = IconData(0xf72b, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf2aa']); // cup:number_square
  static const IconData pin_rounded = IconData(0xf72c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf009c']); // cup:number_square_fill
  static const IconData pinch_rounded = IconData(0xf6ab, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0363']); // cup:hand_draw
  static const IconData play_arrow_rounded = IconData(0xf488, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00a0']); // cup:play_fill
  static const IconData play_circle_fill_rounded = IconData(0xf770, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00a1']); // cup:play_circle_fill
  static const IconData play_circle_outline_rounded = IconData(0xf76f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00a2']); // cup:play_circle
  static const IconData play_lesson_outlined = IconData(0xf771, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf2b4']); // cup:play_rectangle
  static const IconData playlist_add_check_rounded = IconData(0xf84e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00a7']); // cup:text_badge_checkmark
  static const IconData playlist_play_rounded = IconData(0xf6e8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00a9']); // cup:list_bullet
  static const IconData playlist_remove_rounded = IconData(0xf84f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0367']); // cup:text_badge_minus
  static const IconData podcasts_rounded = IconData(0xf63c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00ac']); // cup:dot_radiowaves_left_right
  static const IconData public_rounded = IconData(0xf68d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00c6']); // cup:globe
  static const IconData push_pin_outlined = IconData(0xf76b, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf2d7']); // cup:pin
  static const IconData push_pin_rounded = IconData(0xf76c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00c9']); // cup:pin_fill
  static const IconData qr_code_scanner_rounded = IconData(0xf78d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00cc']); // cup:qrcode_viewfinder
  static const IconData query_stats_rounded = IconData(0xf8b7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00ce']); // cup:chart_bar_alt_fill
  static const IconData question_answer_rounded = IconData(0xf5a5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00cf']); // cup:bubble_left_bubble_right_fill
  static const IconData quiz_rounded = IconData(0xf790, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00d4']); // cup:question_circle_fill
  static const IconData radio_button_checked_rounded = IconData(0xf7e1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00d7']); // cup:smallcircle_fill_circle
  static const IconData radio_button_off_rounded = IconData(0xf401, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00d8']); // cup:circle
  static const IconData radio_button_unchecked_rounded = IconData(0xf401, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00d8']); // cup:circle
  static const IconData record_voice_over_outlined = IconData(0xf895, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf2f3']); // cup:waveform_circle
  static const IconData record_voice_over_rounded = IconData(0xf896, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00e5']); // cup:waveform_circle_fill
  static const IconData redo_rounded = IconData(0xf549, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00e7'], matchTextDirection: true); // cup:arrow_uturn_right
  static const IconData refresh_rounded = IconData(0xf49a, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00e9']); // cup:arrow_clockwise
  static const IconData remove_circle_outline = IconData(0xf463, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['ke518']); // cup:minus_circle
  static const IconData remove_circle_outline_rounded = IconData(0xf463, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00eb']); // cup:minus_circle
  static const IconData remove_circle_rounded = IconData(0xf710, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00ec']); // cup:minus_circle_fill
  static const IconData remove_moderator_outlined = IconData(0xf7d2, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf2fd']); // cup:shield_slash
  static const IconData remove_rounded = IconData(0xf70f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00f1']); // cup:minus
  static const IconData repeat_on_rounded = IconData(0xf7bf, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00f4']); // cup:repeat
  static const IconData repeat_one_rounded = IconData(0xf7c0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00f6']); // cup:repeat_1
  static const IconData repeat_rounded = IconData(0xf7bf, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00f7']); // cup:repeat
  static const IconData replay_rounded = IconData(0xf21c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00fc']); // cup:arrow_counterclockwise
  static const IconData reply_rounded = IconData(0xf4c6, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf00fe'], matchTextDirection: true); // cup:reply
  static const IconData restart_alt_rounded = IconData(0xf21c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0106']); // cup:arrow_counterclockwise
  static const IconData restore_rounded = IconData(0xf21c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf010b']); // cup:arrow_counterclockwise
  static const IconData rotate_left_rounded = IconData(0xf7c5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0114']); // cup:rotate_left
  static const IconData rotate_right_rounded = IconData(0xf7c7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0115']); // cup:rotate_right
  static const IconData rule_rounded = IconData(0xf5c9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf011d']); // cup:checkmark_rectangle
  static const IconData save_alt_rounded = IconData(0xf7f9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0125']); // cup:square_arrow_down
  static const IconData schedule_rounded = IconData(0xf4be, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf012b']); // cup:clock
  static const IconData school_outlined = Icons.school_outlined;
  static const IconData school_rounded = Icons.school_rounded;
  static const IconData science_outlined = IconData(0xf430, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf33d']); // cup:lab_flask
  static const IconData screen_rotation_alt_rounded = IconData(0xf7c7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0817']); // cup:rotate_right
  static const IconData search_off_rounded = IconData(0xf4a5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf013c']); // cup:search
  static const IconData search_rounded = IconData(0xf4a5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf013d']); // cup:search
  static const IconData send_rounded = IconData(0xf734, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0147'], matchTextDirection: true); // cup:paperplane_fill
  static const IconData settings_outlined = IconData(0xf43c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf36e']); // cup:gear_alt
  static const IconData settings_rounded = IconData(0xf43d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0164']); // cup:gear_alt_fill
  static const IconData share_rounded = IconData(0xf4ca, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf016a']); // cup:share
  static const IconData shield_outlined = IconData(0xf7cf, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf379']); // cup:shield
  static const IconData shield_rounded = IconData(0xf7d0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf016b']); // cup:shield_fill
  static const IconData shop_outlined = IconData(0xf57e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf37b']); // cup:bag
  static const IconData shuffle_rounded = IconData(0xf4a9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0177']); // cup:shuffle
  static const IconData skip_next_rounded = IconData(0xf682, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0192']); // cup:forward_end_fill
  static const IconData skip_previous_rounded = IconData(0xf57b, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0193']); // cup:backward_end_fill
  static const IconData slow_motion_video_rounded = IconData(0xf76f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0196']); // cup:play_circle
  static const IconData spa_outlined = Icons.spa_outlined;
  static const IconData spatial_audio_off_rounded = IconData(0xf894, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0820']); // cup:waveform
  static const IconData speed_rounded = IconData(0xf7f5, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01b5']); // cup:speedometer
  static const IconData spellcheck_rounded = IconData(0xf85f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01b6']); // cup:textformat_abc_dottedunderline
  static const IconData sports_score_rounded = IconData(0xf66f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01c6']); // cup:flag_fill
  static const IconData star_border_rounded = IconData(0xf81f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01cf']); // cup:star
  static const IconData star_rounded = IconData(0xf822, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01d4']); // cup:star_fill
  static const IconData stars_rounded = IconData(0xf821, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01d5']); // cup:star_circle_fill
  static const IconData sticky_note_2_outlined = IconData(0xf417, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf3e8']); // cup:square_pencil
  static const IconData sticky_note_2_rounded = IconData(0xf417, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01da']); // cup:square_pencil_fill
  static const IconData stop_circle_rounded = IconData(0xf82a, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01db']); // cup:stop_circle_fill
  static const IconData stop_rounded = IconData(0xf82b, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01dc']); // cup:stop_fill
  static const IconData style_outlined = IconData(0xf815, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf3f6']); // cup:square_stack
  static const IconData summarize_rounded = IconData(0xf639, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01f1']); // cup:doc_text_fill
  static const IconData swipe_rounded = IconData(0xf6ab, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf01fe']); // cup:hand_draw
  static const IconData swipe_vertical_rounded = IconData(0xf51f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0392']); // cup:arrow_up_arrow_down
  static const IconData sync_alt_rounded = IconData(0xf50b, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0204']); // cup:arrow_right_arrow_left
  static const IconData tag_rounded = IconData(0xf728, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0216']); // cup:number
  static const IconData task_alt_rounded = IconData(0xf3fe, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf021a']); // cup:checkmark_circle
  static const IconData text_fields_rounded = IconData(0xf85c, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf021e']); // cup:textformat
  static const IconData thumb_up_alt_outlined = IconData(0xf6b7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf43e']); // cup:hand_thumbsup
  static const IconData thumb_up_alt_rounded = IconData(0xf6b8, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0230']); // cup:hand_thumbsup_fill
  static const IconData timer_outlined = IconData(0xf868, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf44a']); // cup:timer
  static const IconData today_rounded = IconData(0xf8b6, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf023f']); // cup:calendar_today
  static const IconData touch_app_rounded = IconData(0xf6b0, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0245']); // cup:hand_point_right_fill
  static const IconData translate_rounded = IconData(0xf85e, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0250']); // cup:textformat_abc
  static const IconData trending_down_rounded = IconData(0xf8e1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0252'], matchTextDirection: true); // cup:graph_square
  static const IconData trending_up_rounded = IconData(0xf8e1, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0254'], matchTextDirection: true); // cup:graph_square
  static const IconData tune_rounded = IconData(0xf7dc, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0258']); // cup:slider_horizontal_3
  static const IconData undo_rounded = IconData(0xf544, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0261'], matchTextDirection: true); // cup:arrow_uturn_left
  static const IconData verified_outlined = IconData(0xf5cb, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf47c']); // cup:checkmark_seal
  static const IconData verified_rounded = IconData(0xf5cc, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf026e']); // cup:checkmark_seal_fill
  static const IconData verified_user_outlined = IconData(0xf5cd, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf47d']); // cup:checkmark_shield
  static const IconData verified_user_rounded = IconData(0xf5ce, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf026f']); // cup:checkmark_shield_fill
  static const IconData visibility_off_outlined = IconData(0xf662, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf4a0']); // cup:eye_slash
  static const IconData visibility_off_rounded = IconData(0xf663, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0292']); // cup:eye_slash_fill
  static const IconData visibility_outlined = IconData(0xf424, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf4a1']); // cup:eye
  static const IconData visibility_rounded = IconData(0xf425, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0293']); // cup:eye_fill
  static const IconData volume_off_rounded = IconData(0xf3b9, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf0299']); // cup:speaker_slash_fill
  static const IconData volume_up_rounded = IconData(0xf3ba, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf029a']); // cup:speaker_3_fill
  static const IconData volunteer_activism_rounded = IconData(0xf443, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf029b']); // cup:heart_fill
  static const IconData wb_sunny_outlined = IconData(0xf4b6, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf4bc']); // cup:sun_max
  static const IconData wb_sunny_rounded = IconData(0xf4b7, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf02ae']); // cup:sun_max_fill
  static const IconData wb_twilight_rounded = IconData(0xf83f, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf02af']); // cup:sunrise_fill
  static const IconData wifi_off_rounded = IconData(0xf89d, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf02bd']); // cup:wifi_slash
  static const IconData wifi_rounded = IconData(0xf89b, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf02bf']); // cup:wifi
  static const IconData workspace_premium_outlined = IconData(0xf7c4, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf06a1']); // cup:rosette
  static const IconData workspace_premium_rounded = IconData(0xf7c4, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf03c0']); // cup:rosette
  static const IconData wrong_location_outlined = IconData(0xf6f6, fontFamily: _f, fontPackage: _p, fontFamilyFallback: ['kf4d8']); // cup:location_slash

  /// The colour key of a mark: the one it had before the new set, so every row keeps its colour.
  static int keyOf(IconData i) {
    final f = i.fontFamilyFallback;
    if (f != null && f.isNotEmpty && f.first.startsWith('k')) return int.tryParse(f.first.substring(1), radix: 16) ?? i.codePoint;
    return i.codePoint;
  }
}


/// The real Apple symbols, drawn at build time for the iPhone (tool/sym_atlas.swift) and kept by the
/// code of the open glyph they stand for. On Samsung the file is absent and the open glyphs stay.
class SymAtlas {
  SymAtlas._();
  static final Map<int, (ui.Image, double, double)> _img = {};
  static bool get on => _img.isNotEmpty;

  static Future<void> load() async {
    if (kIsWeb || (defaultTargetPlatform != TargetPlatform.iOS && defaultTargetPlatform != TargetPlatform.macOS)) return;
    ByteData d;
    try {
      d = await rootBundle.load('assets/sym/sym.bin');
    } catch (_) {
      return;
    }
    if (d.lengthInBytes < 6 || String.fromCharCodes(d.buffer.asUint8List(d.offsetInBytes, 4)) != 'SYM1') return;
    final n = d.getUint16(4, Endian.little);
    var p = 6;
    final jobs = <Future<void>>[];
    for (var i = 0; i < n && p + 16 <= d.lengthInBytes; i++) {
      final cp = d.getUint32(p, Endian.little);
      final w = d.getFloat32(p + 4, Endian.little), h = d.getFloat32(p + 8, Endian.little);
      final len = d.getUint32(p + 12, Endian.little);
      p += 16;
      if (p + len > d.lengthInBytes) break;
      final bytes = Uint8List.sublistView(d, p, p + len);
      p += len;
      jobs.add(() async {
        try {
          final codec = await ui.instantiateImageCodec(bytes);
          final f = await codec.getNextFrame();
          _img[cp] = (f.image, w / 100, h / 100);
        } catch (_) {}
      }());
    }
    await Future.wait(jobs);
  }

  static (ui.Image, double, double)? of(IconData i) {
    if (_img.isEmpty) return null;
    if (i.fontFamily == 'CupertinoIcons') return _img[i.codePoint];
    if (i.fontFamily == 'MaterialIcons') return _img[i.codePoint | 0x80000000];
    return null;
  }
}

/// The app's icon: the real Apple symbol on iPhone where there is one, the glyph everywhere else.
/// It takes the place of Flutter's own Icon in every page, with the same settings.
class Icon extends StatelessWidget {
  final IconData? icon;
  final double? size, fill, weight, grade, opticalSize;
  final Color? color;
  final List<Shadow>? shadows;
  final String? semanticLabel;
  final TextDirection? textDirection;
  final bool? applyTextScaling;
  final BlendMode? blendMode;
  final FontWeight? fontWeight;
  const Icon(this.icon,
      {super.key,
      this.size,
      this.fill,
      this.weight,
      this.grade,
      this.opticalSize,
      this.color,
      this.shadows,
      this.semanticLabel,
      this.textDirection,
      this.applyTextScaling,
      this.blendMode,
      this.fontWeight});

  @override
  Widget build(BuildContext context) {
    final i = icon;
    // the three lines of a list or an index, wherever they stand: the app's own, each shorter than
    // the one above it
    if (i != null && i == Sf.menu_rounded) {
      final t = IconTheme.of(context);
      return MenuLines(size: size ?? t.size ?? 24, color: color ?? t.color ?? const Color(0xFF1F1B14));
    }
    final sym = i == null ? null : SymAtlas.of(i);
    if (sym == null) {
      return m.Icon(i,
          size: size,
          fill: fill,
          weight: weight,
          grade: grade,
          opticalSize: opticalSize,
          color: color,
          shadows: shadows,
          semanticLabel: semanticLabel,
          textDirection: textDirection,
          applyTextScaling: applyTextScaling,
          blendMode: blendMode,
          fontWeight: fontWeight);
    }
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    var c = color ?? theme.color ?? const Color(0xFF000000);
    if (color == null && theme.opacity != null && theme.opacity != 1) c = c.withValues(alpha: c.a * theme.opacity!);
    // a symbol is drawn as Apple draws it beside text: its point size a little under the box
    final pt = s * 0.84;
    final w = sym.$2 * pt, h = sym.$3 * pt;
    Widget img = RawImage(image: sym.$1, width: w, height: h, color: c, colorBlendMode: BlendMode.srcIn, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    final dir = textDirection ?? Directionality.maybeOf(context);
    if (i!.matchTextDirection && dir == TextDirection.rtl) {
      img = Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(-1, 1, 1), child: img);
    }
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          width: s,
          height: s,
          child: OverflowBox(minWidth: 0, minHeight: 0, maxWidth: math.max(s, w), maxHeight: math.max(s, h), child: Center(child: img)),
        ),
      ),
    );
  }
}

/// The mark of a list or an index: three lines with round ends, each shorter than the one above it,
/// all ending at the same side, as lines of writing do.
class MenuLines extends StatelessWidget {
  final double size;
  final Color color;
  const MenuLines({super.key, this.size = 24, required this.color});
  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size, child: CustomPaint(painter: _MenuLinesPaint(color)));
}

class _MenuLinesPaint extends CustomPainter {
  final Color color;
  const _MenuLinesPaint(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final p = Paint()
      ..color = color
      ..strokeWidth = w * 0.092
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final right = w * 0.88, full = w * 0.76;
    const lens = [1.0, 0.70, 0.42];
    for (var k = 0; k < 3; k++) {
      final y = s.height * (0.27 + 0.23 * k);
      canvas.drawLine(Offset(right, y), Offset(right - full * lens[k], y), p);
    }
  }

  @override
  bool shouldRepaint(_MenuLinesPaint old) => old.color != color;
}
