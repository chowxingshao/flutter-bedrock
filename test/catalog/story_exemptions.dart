import 'package:flutter_bedrock/shared/widgets/app_double_back_to_exit.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/loading_overlay.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_unsaved_changes_guard.dart';
import 'package:flutter_bedrock/shared/widgets/role_gate.dart';

/// Shared widgets with no story, each with the reason. Keys are real types,
/// so renaming a widget breaks compilation instead of leaving a stale entry.
final Map<Type, String> storyExemptions = {
  AppDoubleBackToExit:
      'Behavior only (Android back on a root route); nothing to show alone.',
  AppUnsavedChangesGuard:
      'Behavior only (asks before leaving a dirty form); the Items form uses it.',
  LoadingOverlay:
      'Driven by the app-wide LoadingController; mounted once at the app root.',
  RoleGate:
      'Reads the signed-in session; the catalog runs without auth services.',
};
