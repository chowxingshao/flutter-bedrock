import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_button/app_icon_button.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Sets a new password using the OTP. The [email] and [code] are passed from
/// the OTP verification screen. **UI scaffolding only** — the submit is a
/// documented stub.
///
/// // TODO: call your backend — reset the password for [email] using [code]
/// // and the new password, validating the code as part of that call.
class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({
    required this.email,
    required this.code,
    super.key,
  });

  final String email;
  final String code;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);

    // TODO: call your backend to reset the password for widget.email using
    // widget.code and _password.text.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    setState(() => _loading = false);

    context.showSuccessSnackBar(context.l10n.resetSuccess);
    context.goNamed(Routes.loginName);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AuthScaffold(
      title: l10n.resetTitle,
      subtitle: l10n.resetSubtitle,
      children: [
        Form(
          key: _formKey,
          child: Column(
            children: [
              AppTextField(
                controller: _password,
                label: l10n.resetNewPassword,
                helperText: l10n.resetNewPasswordHelper,
                obscureText: _obscure,
                textInputAction: TextInputAction.next,
                prefixIcon: const AppIcon(AppIcons.lock),
                suffixIcon: AppIconButton(
                  icon: _obscure ? AppIcons.view : AppIcons.hide,
                  variant: AppButtonVariant.text,
                  size: AppSize.small,
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
                validator: (value) => (value == null || value.length < 8)
                    ? l10n.validatorPasswordTooShort
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _confirm,
                label: l10n.resetConfirmPassword,
                helperText: l10n.resetConfirmHelper,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                prefixIcon: const AppIcon(AppIcons.lock),
                onSubmitted: (_) => _submit(),
                validator: (value) => value != _password.text
                    ? l10n.validatorPasswordsDoNotMatch
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: l10n.resetSubmit,
          isLoading: _loading,
          onPressed: _submit,
        ),
      ],
    );
  }
}
