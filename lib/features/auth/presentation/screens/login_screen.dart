import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/route_policy.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_banner/app_banner.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_shake.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _loading = false;
  bool _error = false;
  bool _expired = false;
  int _failedAttempts = 0;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionManagerProvider);
    _expired = session.lastSignOutReason == SignOutReason.expired;
    // Shown once: clear it so Back does not redirect here again.
    session.acknowledgeSignOutReason();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_loading || !_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = false;
    });
    final result = await ref
        .read(authRepositoryProvider)
        .signIn(_email.text, _password.text);
    if (!mounted) return;
    if (result is Success) {
      final returnPath = safeReturnPath(
        GoRouterState.of(context).uri.queryParameters['from'],
      );
      final router = GoRouter.of(context);
      // Tabs are opened directly; other routes are pushed over Home so Back
      // has somewhere to go.
      if (policyFor(Uri.parse(returnPath).path)?.shellTab ?? true) {
        router.go(returnPath);
      } else {
        router.go(Routes.home);
        await router.push<void>(returnPath);
      }
    } else {
      setState(() {
        _loading = false;
        _error = true;
        _failedAttempts++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AppScaffold(
      title: l.loginWelcomeBack,
      body: Form(
        key: _form,
        child: ListView(
          children: [
            if (_expired) ...[
              AppBanner(
                message: l.loginSessionExpired,
                leading: const AppIcon(AppIcons.lock),
                actions: [
                  AppButton(
                    label: l.commonDismiss,
                    variant: AppButtonVariant.text,
                    fullWidth: false,
                    onPressed: () => setState(() => _expired = false),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(l.authDemoNotice),
            const SizedBox(height: AppSpacing.lg),
            AppShake(
              trigger: _failedAttempts,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    controller: _email,
                    label: l.loginEmail,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => v == null || v.trim().isEmpty
                        ? l.loginEmailRequired
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _password,
                    label: l.loginPassword,
                    obscureText: true,
                    validator: (v) =>
                        v == null || v.isEmpty ? l.loginPasswordRequired : null,
                  ),
                ],
              ),
            ),
            if (_error)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text(l.itemsError),
              ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: l.loginSignIn,
              isLoading: _loading,
              onPressed: _signIn,
            ),
          ],
        ),
      ),
    );
  }
}
