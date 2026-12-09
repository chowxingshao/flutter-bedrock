import 'package:flutter/material.dart';
import 'package:flutter_bedrock/debug/panels/actions_panel.dart';
import 'package:flutter_bedrock/debug/panels/environment_panel.dart';
import 'package:flutter_bedrock/debug/panels/logs_panel.dart';
import 'package:flutter_bedrock/debug/panels/services_panel.dart';
import 'package:flutter_bedrock/debug/panels/session_panel.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_tabs/app_tabs.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_app_bar/app_app_bar.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';

/// The drawer's close button. Tests close the drawer by this key: its
/// 'Close' tooltip can repeat in the app beneath.
const Key debugDrawerCloseKey = ValueKey('debug-drawer-close');

/// The drawer: one tab per panel (docs/debug-drawer.md). English-only (it
/// never ships in prod). It is the root of the host's own Navigator, so it
/// shows no back button; Android back is the host's.
class DebugDrawer extends StatelessWidget {
  const DebugDrawer({
    required this.onClose,
    required this.onHideButton,
    super.key,
  });

  /// Closes the drawer.
  final VoidCallback onClose;

  /// Closes the drawer and hides the bug button until restart.
  final VoidCallback onHideButton;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: 'Debug tools',
    padding: EdgeInsets.zero,
    showOfflineBanner: false,
    actions: [
      AppBarAction(
        key: debugDrawerCloseKey,
        icon: AppIcons.close,
        tooltip: 'Close',
        onPressed: onClose,
      ),
    ],
    body: AppTabs(
      isScrollable: true,
      tabs: [
        const AppTab(label: 'Environment', child: EnvironmentPanel()),
        const AppTab(label: 'Logs', child: LogsPanel()),
        const AppTab(label: 'Session', child: SessionPanel()),
        const AppTab(label: 'Services', child: ServicesPanel()),
        AppTab(
          label: 'Actions',
          child: ActionsPanel(onClose: onClose, onHideButton: onHideButton),
        ),
      ],
    ),
  );
}
