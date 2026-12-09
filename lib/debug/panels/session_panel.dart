import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/debug/debug_format.dart';
import 'package:flutter_bedrock/debug/panels/debug_section.dart';
import 'package:flutter_bedrock/debug/token_expiry.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Session tab: who is signed in and when the tokens expire. Never shows a
/// token: only times derived from it (token_expiry.dart).
class SessionPanel extends ConsumerWidget {
  const SessionPanel({this.now, super.key});

  final DateTime Function()? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authEnabledProvider)) {
      return const Center(
        child: Text('Authentication is off (ENABLE_AUTH=false).'),
      );
    }
    final session = ref.watch(sessionManagerProvider);
    final backend = ref.watch(mockBackendProvider);
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final current = (now ?? DateTime.now)();
        String expiry(String? token) {
          if (token == null) return '—';
          final at = tokenExpiry(token, mockExpiry: backend?.tokenExpiresAt);
          if (at == null) return 'unknown (opaque token)';
          return '${formatDebugTime(at)} '
              '(${formatDebugRemaining(at, current)})';
        }

        final user = session.currentUser;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            DebugSection(
              title: 'Session',
              children: [
                DebugValueRow('Status', session.status.name),
                DebugValueRow('Generation', '${session.generation}'),
                DebugValueRow(
                  'Last sign-out reason',
                  session.lastSignOutReason?.name ?? '—',
                ),
              ],
            ),
            DebugSection(
              title: 'User',
              children: [
                DebugValueRow('Id', user?.id ?? '—'),
                DebugValueRow('Name', user?.displayName ?? '—'),
                DebugValueRow('Email', user?.email ?? '—'),
              ],
            ),
            DebugSection(
              title: 'Tokens',
              children: [
                DebugValueRow(
                  'Access token expires',
                  expiry(session.sessionToken),
                ),
                DebugValueRow(
                  'Refresh token expires',
                  expiry(session.refreshToken),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
