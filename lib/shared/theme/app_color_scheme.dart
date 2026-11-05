import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';

/// Alpha of the base palette's `primaryContainer` relative to its `primary`
/// (`0x4D` / `0xFF` in [AppColors.light]/[AppColors.dark]) — reused so every
/// world's container tint stays proportional to its own accent.
const double _containerAlpha = 0x4D / 0xFF;

/// A selectable theme "world" — a complete, self-contained look: its own
/// background, surface, border and accent, not a light/dark toggle plus an
/// accent tint on a shared neutral base.
///
/// Five worlds are light, five are dark; four share a hue with a dark twin
/// (`sage`↔`forestNight`, `coral`↔`ember`, `sky`↔`midnight`, `lilac`↔`plum`) so
/// picking "green, but dark" is one choice instead of two independent settings.
/// `charcoal` is the hue-neutral "I just want dark" option.
///
/// Every world overrides `primary`/`onPrimary`/`primaryContainer`/
/// `onPrimaryContainer` (the accent) and the neutral chrome it's built
/// around — `background`/`backgroundSecondary`/`surface`/`surfaceVariant`/
/// `surfaceContainer`/`border`/`divider`/`shimmer`/`textPrimary`/
/// `textSecondary` — starting from [AppColors.light] or [AppColors.dark]
/// (per its mood) for everything else. `secondary`/`tertiary` are deliberately
/// left as that base's neutral tone in every world (they're the "muted, works
/// anywhere" role — see the `AppTone.secondary` idiom used for quiet icon
/// buttons throughout the app), and semantic colours
/// (`success`/`warning`/`info`/`error`) and their containers are left
/// completely untouched, to protect their meaning: e.g. `coral`/`ember`'s
/// accent sits close to the fixed error red — a known, accepted tension
/// rather than a per-world error re-hue.
///
/// [sage] is byte-identical to [AppColors.light] (today's default) — no
/// migration churn for existing users' first launch after this ships.
///
/// To add a world: add a value here and its palette in `_apply`/`_lightBase`/
/// `_darkBase` — the picker UI and theming pick it up automatically.
enum AppColorScheme {
  sage,
  forestNight,
  coral,
  ember,
  amber,
  sky,
  midnight,
  lilac,
  plum,
  charcoal
  ;

  /// This world's complete palette.
  AppColors get colors => switch (this) {
    // Byte-identical to the base light palette — see the class doc.
    AppColorScheme.sage => AppColors.light,

    AppColorScheme.forestNight => AppColors.dark.copyWith(
      primary: const Color(0xFF5FCB8F),
      onPrimary: const Color(0xFF0B1F14),
      primaryContainer: const Color(0xFF5FCB8F).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFF5FCB8F),
      background: const Color(0xFF0E1512),
      backgroundSecondary: const Color(0xFF10201A),
      surface: const Color(0xFF16211C),
      surfaceVariant: const Color(0xFF1B2822),
      surfaceContainer: const Color(0xFF1B2822),
      border: const Color(0xFF24352C),
      divider: const Color(0xFF24352C),
      shimmer: const Color(0xFF1B2822),
      textPrimary: const Color(0xFFE7F1EB),
      textSecondary: const Color(0xFF9DB3A6),
    ),

    AppColorScheme.coral => AppColors.light.copyWith(
      primary: const Color(0xFFD64550),
      onPrimary: const Color(0xFFFFFFFF),
      primaryContainer: const Color(0xFFD64550).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFFD64550),
      background: const Color(0xFFFCF7F6),
      backgroundSecondary: const Color(0xFFFBEDEA),
      surface: const Color(0xFFFFFFFF),
      surfaceVariant: const Color(0xFFFBE9E6),
      surfaceContainer: const Color(0xFFFBE9E6),
      border: const Color(0xFFF3DEDB),
      divider: const Color(0xFFF3DEDB),
      shimmer: const Color(0xFFFBE9E6),
      textPrimary: const Color(0xFF241A19),
      textSecondary: const Color(0xFF6B5654),
    ),

    AppColorScheme.ember => AppColors.dark.copyWith(
      primary: const Color(0xFFF0847A),
      onPrimary: const Color(0xFF2A0E0B),
      primaryContainer: const Color(0xFFF0847A).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFFF0847A),
      background: const Color(0xFF180E0D),
      backgroundSecondary: const Color(0xFF241210),
      surface: const Color(0xFF1F1210),
      surfaceVariant: const Color(0xFF291815),
      surfaceContainer: const Color(0xFF291815),
      border: const Color(0xFF3A211D),
      divider: const Color(0xFF3A211D),
      shimmer: const Color(0xFF291815),
      textPrimary: const Color(0xFFF5E4E1),
      textSecondary: const Color(0xFFB79490),
    ),

    AppColorScheme.amber => AppColors.light.copyWith(
      primary: const Color(0xFFD99A2B),
      onPrimary: const Color(0xFF3A2705),
      primaryContainer: const Color(0xFFD99A2B).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFFD99A2B),
      background: const Color(0xFFFCF9F1),
      backgroundSecondary: const Color(0xFFF7EDD8),
      surface: const Color(0xFFFFFFFF),
      surfaceVariant: const Color(0xFFF7EAC9),
      surfaceContainer: const Color(0xFFF7EAC9),
      border: const Color(0xFFF0DFB8),
      divider: const Color(0xFFF0DFB8),
      shimmer: const Color(0xFFF7EAC9),
      textPrimary: const Color(0xFF221D12),
      textSecondary: const Color(0xFF6E644C),
    ),

    AppColorScheme.sky => AppColors.light.copyWith(
      primary: const Color(0xFF3B82C4),
      onPrimary: const Color(0xFFFFFFFF),
      primaryContainer: const Color(0xFF3B82C4).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFF3B82C4),
      background: const Color(0xFFF6FAFC),
      backgroundSecondary: const Color(0xFFE9F3FA),
      surface: const Color(0xFFFFFFFF),
      surfaceVariant: const Color(0xFFE3F0F9),
      surfaceContainer: const Color(0xFFE3F0F9),
      border: const Color(0xFFD9E9F3),
      divider: const Color(0xFFD9E9F3),
      shimmer: const Color(0xFFE3F0F9),
      textPrimary: const Color(0xFF171F26),
      textSecondary: const Color(0xFF5C6B76),
    ),

    AppColorScheme.midnight => AppColors.dark.copyWith(
      primary: const Color(0xFF7B9CF0),
      onPrimary: const Color(0xFF0B1330),
      primaryContainer: const Color(0xFF7B9CF0).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFF7B9CF0),
      background: const Color(0xFF0A0F1A),
      backgroundSecondary: const Color(0xFF0E1524),
      surface: const Color(0xFF121A2B),
      surfaceVariant: const Color(0xFF172137),
      surfaceContainer: const Color(0xFF172137),
      border: const Color(0xFF263252),
      divider: const Color(0xFF263252),
      shimmer: const Color(0xFF172137),
      textPrimary: const Color(0xFFE4E9F7),
      textSecondary: const Color(0xFF9AA6C7),
    ),

    AppColorScheme.lilac => AppColors.light.copyWith(
      primary: const Color(0xFF8B5CD6),
      onPrimary: const Color(0xFFFFFFFF),
      primaryContainer: const Color(0xFF8B5CD6).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFF8B5CD6),
      background: const Color(0xFFFAF7FC),
      backgroundSecondary: const Color(0xFFF1E9F9),
      surface: const Color(0xFFFFFFFF),
      surfaceVariant: const Color(0xFFECE0F6),
      surfaceContainer: const Color(0xFFECE0F6),
      border: const Color(0xFFE7D9F2),
      divider: const Color(0xFFE7D9F2),
      shimmer: const Color(0xFFECE0F6),
      textPrimary: const Color(0xFF1F1A24),
      textSecondary: const Color(0xFF655C6D),
    ),

    AppColorScheme.plum => AppColors.dark.copyWith(
      primary: const Color(0xFFC79EF2),
      onPrimary: const Color(0xFF200B2E),
      primaryContainer: const Color(0xFFC79EF2).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFFC79EF2),
      background: const Color(0xFF150E1C),
      backgroundSecondary: const Color(0xFF1E1329),
      surface: const Color(0xFF1B1224),
      surfaceVariant: const Color(0xFF241A31),
      surfaceContainer: const Color(0xFF241A31),
      border: const Color(0xFF362448),
      divider: const Color(0xFF362448),
      shimmer: const Color(0xFF241A31),
      textPrimary: const Color(0xFFEFE5F6),
      textSecondary: const Color(0xFFB39CC2),
    ),

    AppColorScheme.charcoal => AppColors.dark.copyWith(
      primary: const Color(0xFF7C8B99),
      onPrimary: const Color(0xFFFFFFFF),
      primaryContainer: const Color(0xFF7C8B99).withValues(
        alpha: _containerAlpha,
      ),
      onPrimaryContainer: const Color(0xFF7C8B99),
      background: const Color(0xFF131417),
      backgroundSecondary: const Color(0xFF17191D),
      surface: const Color(0xFF1A1C20),
      surfaceVariant: const Color(0xFF202226),
      surfaceContainer: const Color(0xFF202226),
      border: const Color(0xFF2C2E33),
      divider: const Color(0xFF2C2E33),
      shimmer: const Color(0xFF202226),
      textPrimary: const Color(0xFFE7E8EA),
      textSecondary: const Color(0xFFA0A3A8),
    ),
  };

  /// Whether this world is a dark-mood world.
  bool get isDark => colors.brightness == Brightness.dark;

  /// A representative swatch (the accent) for the picker UI.
  Color get swatch => colors.primary;

  /// Human-readable name.
  String get label => switch (this) {
    AppColorScheme.sage => 'Sage',
    AppColorScheme.forestNight => 'Forest Night',
    AppColorScheme.coral => 'Coral',
    AppColorScheme.ember => 'Ember',
    AppColorScheme.amber => 'Amber',
    AppColorScheme.sky => 'Sky',
    AppColorScheme.midnight => 'Midnight',
    AppColorScheme.lilac => 'Lilac',
    AppColorScheme.plum => 'Plum',
    AppColorScheme.charcoal => 'Charcoal',
  };
}
