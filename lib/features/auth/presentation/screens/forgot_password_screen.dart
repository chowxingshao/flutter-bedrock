import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Requests a password-reset code. **UI scaffolding only** — the submit is a
/// documented stub.
///
/// // TODO: call your backend — request a password-reset OTP for
/// // `_email.text`. A real backend typically never reveals whether the
/// // account exists, so a "success" here should mean "sent if it exists".
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    // TODO: call your backend to request a reset OTP for _email.text.trim().
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() => _loading = false);

    context.goNamed(Routes.otpVerificationName, extra: _email.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AuthScaffold(
      title: l10n.forgotTitle,
      subtitle: l10n.forgotSubtitle,
      children: [
        Form(
          key: _formKey,
          child: AppTextField(
            controller: _email,
            label: l10n.loginEmail,
            helperText: l10n.forgotEmailHelper,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            prefixIcon: const AppIcon(AppIcons.mail),
            onSubmitted: (_) => _submit(),
            validator: (value) => (value == null || value.trim().isEmpty)
                ? l10n.loginEmailRequired
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: l10n.forgotSend,
          isLoading: _loading,
          onPressed: _submit,
        ),
        const SizedBox(height: AppSpacing.sm),
        Center(
          child: AppButton(
            label: l10n.authBackToLogin,
            variant: AppButtonVariant.text,
            size: AppSize.small,
            fullWidth: false,
            onPressed: () => context.goNamed(Routes.loginName),
          ),
        ),
      ],
    );
  }
}
