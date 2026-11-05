import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/security/biometric_service.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_icon_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_button/app_icon_button.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// A one-shot gate for the login screen's biometric auto-prompt. An explicit
/// sign-out sets [suppressNext] so the auto-prompt is skipped once (the manual
/// button still works) — otherwise the saved credentials would immediately
/// sign the user back in. In-memory only: a fresh app launch (e.g. after a
/// session expiry) starts un-suppressed, so auto-prompt resumes.
class BiometricAutoPromptGate {
  bool suppressNext = false;
}

/// Kept alive (plain [Provider]) so the flag survives a sign-out → login
/// navigation within the same app session.
final biometricAutoPromptGateProvider = Provider<BiometricAutoPromptGate>(
  (_) => BiometricAutoPromptGate(),
);

/// Email/password sign-in. **UI scaffolding only** — there is no auth
/// repository/backend in this template. [_submit] performs a single local
/// `sessionManager.markAuthenticated(...)` with a placeholder [CurrentUser]
/// so the guard flow (splash → login → shell) runs end-to-end.
///
/// // TODO: call your backend — replace [_authenticate]'s body with a real
/// // sign-in request, and map its response into a `CurrentUser` + session
/// // token.
///
/// Also demonstrates biometric quick sign-in (via `BiometricService` +
/// `CredentialStore`, both already wired in `core/`) when the device supports
/// it and credentials were saved by a previous sign-in.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _loading = false;

  /// Small settle delay before the biometric system sheet auto-prompts on open,
  /// so it doesn't punch through the first frame.
  static const _settleBeforePrompt = Duration(milliseconds: 500);

  /// Whether the device supports biometrics — gates the biometric button.
  bool _biometricAvailable = false;

  /// The enrolled biometric kind, so the button shows a face vs fingerprint
  /// glyph. Defaults to fingerprint until resolved.
  BiometricKind _biometricKind = BiometricKind.fingerprint;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreAndPrompt());
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// On open: prefill the remembered email, show the biometric button whenever
  /// the device supports biometrics, and — when a full credential set is also
  /// saved — immediately prompt for a scan to sign in.
  Future<void> _restoreAndPrompt() async {
    final credentials = ref.read(credentialStoreProvider);
    final saved = await credentials.read();
    if (!mounted) return;

    // Prefill the email from the saved credential set, or the remembered email.
    if (saved != null) {
      _email.text = saved.email;
    } else {
      final email = await credentials.readEmail();
      if (!mounted) return;
      if (email != null) _email.text = email;
    }

    // Surface the manual button whenever the hardware supports biometrics —
    // independent of saved credentials (tapping it without any prompts the user
    // to sign in once with a password first).
    final biometrics = ref.read(biometricServiceProvider);
    final available = await biometrics.isAvailable();
    final kind = available ? await biometrics.availableKind() : null;
    if (!mounted) return;
    if (available) {
      setState(() {
        _biometricAvailable = true;
        _biometricKind = kind ?? BiometricKind.fingerprint;
      });
    }

    // Auto-prompt once on open only when there's a full credential set to use —
    // unless we just came from an explicit sign-out (then wait for a tap). The
    // one-shot flag is consumed here so a later app open still auto-prompts.
    final gate = ref.read(biometricAutoPromptGateProvider);
    final suppress = gate.suppressNext;
    gate.suppressNext = false;
    if (available && saved != null && !suppress) {
      await Future<void>.delayed(_settleBeforePrompt);
      if (!mounted) return;
      await _biometricSignIn();
    }
  }

  /// Signs in with the saved credentials after a biometric scan — driven both by
  /// the auto-prompt on open and the "sign in with biometrics" button. A
  /// cancelled scan is a no-op; missing credentials / unavailable hardware show
  /// a hint (only reachable via the button).
  Future<void> _biometricSignIn() async {
    final l10n = context.l10n;
    final credentials = ref.read(credentialStoreProvider);
    final saved = await credentials.read();
    if (!mounted) return;
    if (saved == null) {
      context.showErrorSnackBar(l10n.loginBiometricNoCredentials);
      return;
    }
    final biometrics = ref.read(biometricServiceProvider);
    if (!await biometrics.isAvailable()) {
      if (mounted) context.showErrorSnackBar(l10n.loginBiometricUnavailable);
      return;
    }
    if (!await biometrics.authenticate(l10n.biometricReason)) return;
    if (!mounted) return;
    await _authenticate(email: saved.email, password: saved.password);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    await _authenticate(email: _email.text.trim(), password: _password.text);
  }

  /// // TODO: call your backend. This template has no auth repository — it
  /// signs in locally with a placeholder [CurrentUser] so the router's guard
  /// flow (splash → login → shell) runs end-to-end. Replace this with a real
  /// sign-in request once you have a backend, and remember the credentials
  /// (for biometric quick sign-in) only after that request succeeds.
  Future<void> _authenticate({
    required String email,
    required String password,
  }) async {
    setState(() => _loading = true);
    final session = ref.read(sessionManagerProvider);
    final credentials = ref.read(credentialStoreProvider);

    // Simulate request latency so the loading state is visible.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    await credentials.save(email: email, password: password);
    await session.markAuthenticated(
      sessionToken: 'local-placeholder-token',
      user: CurrentUser(id: email, displayName: email, email: email),
    );
    // No further navigation call needed — the router's `refreshListenable`
    // picks up the session change and redirects to the shell.
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;

    return AuthScaffold(
      showBackButton: false,
      title: l10n.loginWelcomeBack,
      subtitle: l10n.loginWelcomeSubtitle,
      children: [
        Form(
          key: _formKey,
          child: Column(
            children: [
              AppTextField(
                controller: _email,
                hint: l10n.loginEmail,
                helperText: l10n.loginEmailHelper,
                prefixIcon: AppIcon(
                  AppIcons.mail,
                  size: AppIconSize.sm,
                  color: colors.textSecondary,
                ),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                validator: (value) => (value == null || value.trim().isEmpty)
                    ? l10n.loginEmailRequired
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _password,
                hint: l10n.loginPassword,
                obscureText: _obscure,
                prefixIcon: AppIcon(
                  AppIcons.lock,
                  size: AppIconSize.sm,
                  color: colors.textSecondary,
                ),
                suffixIcon: AppIconButton(
                  icon: _obscure ? AppIcons.view : AppIcons.hide,
                  variant: AppButtonVariant.text,
                  size: AppSize.small,
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                onSubmitted: (_) => _submit(),
                validator: (value) => (value == null || value.isEmpty)
                    ? l10n.loginPasswordRequired
                    : null,
              ),
            ],
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: AppButton(
            onPressed: () => context.pushNamed(Routes.forgotPasswordName),
            label: l10n.loginForgotPassword,
            variant: AppButtonVariant.text,
            fullWidth: false,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: l10n.loginSignIn,
          isLoading: _loading,
          onPressed: _submit,
        ),
        // Manual biometric sign-in — shown only when the device supports it.
        if (_biometricAvailable) ...[
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: AppIconButton(
              icon: _biometricKind == BiometricKind.face
                  ? AppIcons.faceId
                  : AppIcons.fingerprint,
              variant: AppButtonVariant.outlined,
              tone: AppTone.secondary,
              size: AppSize.large,
              tooltip: l10n.loginUseBiometric,
              onPressed: _loading ? null : _biometricSignIn,
            ),
          ),
        ],
      ],
    );
  }
}
