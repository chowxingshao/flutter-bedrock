import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_with_container/app_icon_with_container.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_state_view.dart';

/// A centred error state — Figma `AppErrorView` (`127:18`): a solid-tone icon
/// badge, bold title, secondary message, and an optional retry action, on
/// [AppStateView]'s shared layout.
///
/// Pass either a raw [message] or an [exception] (its `.message` is shown).
/// A `MaintenanceException` shows localized maintenance text.
/// Use this as the failure branch when rendering a `Result`/`AsyncValue`.
class AppErrorView extends StatelessWidget {
  const AppErrorView({
    this.message,
    this.exception,
    this.title,
    this.onRetry,
    this.retryLabel,
    this.tone = AppTone.error,
    this.backgroundColor,
    this.foregroundColor,
    super.key,
  });

  final String? message;
  final AppException? exception;

  /// Headline above the message. Defaults to `context.l10n.errorTitle`
  /// ("Something went wrong").
  final String? title;

  final VoidCallback? onRetry;

  /// The retry button's label. Defaults to `context.l10n.actionRetry`.
  final String? retryLabel;

  /// Icon-badge + retry-action tone. Figma shows a solid fill (not a soft
  /// container), so — unlike [AppEmptyState] — this renders `tone.color` /
  /// `tone.onColor`, not the container pair. Defaults to [AppTone.error].
  final AppTone tone;

  /// Icon-badge fill override; defaults to the colour resolved from [tone].
  final Color? backgroundColor;

  /// Icon-badge glyph tint override; defaults to the colour resolved from
  /// [tone].
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final resolvedTone = tone.resolve(colors);
    // A 503 gets localized maintenance copy and a certificate pin failure
    // gets localized security copy instead of the mapper's English message
    // (docs/app-gates.md, docs/security.md); an explicit message still wins.
    final maintenance = exception is MaintenanceException;
    final insecure = exception is CertificatePinningException;
    final text =
        message ??
        (maintenance
            ? l10n.errorMaintenanceMessage
            : insecure
            ? l10n.errorInsecureConnection
            : exception?.message) ??
        l10n.errorGeneric;

    return AppStateView(
      title:
          title ??
          (maintenance ? l10n.appGateMaintenanceTitle : l10n.errorTitle),
      message: text,
      graphic: AppIconWithContainer(
        icon: AppIcon(
          AppIcons.error,
          color: foregroundColor ?? resolvedTone.onColor,
        ),
        background: backgroundColor ?? resolvedTone.color,
        // Figma spec: 32px icon inside the 64px badge.
        size: AppSize.large,
      ),
      action: onRetry == null
          ? null
          : AppButton(
              label: retryLabel ?? l10n.actionRetry,
              icon: AppIcons.refresh,
              fullWidth: false,
              tone: tone,
              onPressed: onRetry,
            ),
    );
  }
}
