import 'dart:async';

import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Verifies the OTP sent to [email]. **UI scaffolding only** — the code is
/// never actually checked here (a real backend typically validates it as
/// part of the reset call instead).
///
/// // TODO: call your backend — request another OTP for [email] from
/// // [_requestAnotherOtp].
class OtpVerificationScreen extends ConsumerStatefulWidget {
  const OtpVerificationScreen({required this.email, super.key});

  final String email;

  @override
  ConsumerState<OtpVerificationScreen> createState() =>
      _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends ConsumerState<OtpVerificationScreen> {
  late List<TextEditingController> _otpControllers;
  late List<FocusNode> _focusNodes;
  int _secondsRemaining = 60;
  late Timer _timer;
  bool _canRequestOtp = false;

  /// Width of each OTP digit box — a one-off, so named here rather than in
  /// the shared sizing scale.
  static const double _otpBoxWidth = 52;

  @override
  void initState() {
    super.initState();
    _otpControllers = List.generate(6, (_) => TextEditingController());
    _focusNodes = List.generate(6, (_) => FocusNode());
    _startTimer();
  }

  void _startTimer() {
    _secondsRemaining = 60;
    _canRequestOtp = false;
    if (mounted) {
      setState(() {});
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _secondsRemaining--;
          if (_secondsRemaining <= 0) {
            timer.cancel();
            _canRequestOtp = true;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    for (final controller in _otpControllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  String _getOtp() => _otpControllers.map((c) => c.text).join();

  /// A digit was entered (or cleared by the user) in field [index].
  void _onOtpFieldChanged(String value, int index) {
    if (value.isNotEmpty) {
      // Advance to the next field, or close the keyboard on the last one.
      if (index < 5) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    }
  }

  /// Handles backspace pressed while field [index] is already empty: clear the
  /// previous digit and move focus back to it. Returns [KeyEventResult.ignored]
  /// so the text field still processes normal input.
  KeyEventResult _onOtpFieldKey(KeyEvent event, int index) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.backspace &&
        _otpControllers[index].text.isEmpty &&
        index > 0) {
      // Clearing programmatically does not fire onChanged, so no cascade.
      _otpControllers[index - 1].clear();
      _focusNodes[index - 1].requestFocus();
    }
    return KeyEventResult.ignored;
  }

  void _continue() {
    final otp = _getOtp();
    if (otp.length != 6) {
      context.showErrorSnackBar(context.l10n.validatorRequired);
      return;
    }

    FocusScope.of(context).unfocus();
    // This template's backend has no verify step — the code would normally be
    // validated when resetting the password. Carry the email + code forward.
    context.goNamed(
      Routes.resetPasswordName,
      extra: (email: widget.email, code: otp),
    );
  }

  Future<void> _requestAnotherOtp() async {
    // TODO: call your backend to request another OTP for widget.email.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    _startTimer();
    for (final controller in _otpControllers) {
      controller.clear();
    }
    _focusNodes[0].requestFocus();
    context.showSuccessSnackBar(context.l10n.otpSent);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return AuthScaffold(
      title: l10n.otpTitle,
      subtitle: l10n.otpSubtitle,
      children: [
        Text(
          widget.email,
          textAlign: TextAlign.center,
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(
            6,
            (index) => SizedBox(
              width: _otpBoxWidth,
              // A non-focusable ancestor that observes key events bubbling up
              // from the focused text field — so backspace on an empty box can
              // jump back without stealing focus from the field.
              child: Focus(
                canRequestFocus: false,
                skipTraversal: true,
                onKeyEvent: (_, event) => _onOtpFieldKey(event, index),
                child: AppTextField(
                  controller: _otpControllers[index],
                  focusNode: _focusNodes[index],
                  autofocus: index == 0,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(1),
                  ],
                  onChanged: (value) => _onOtpFieldChanged(value, index),
                  validator: (value) => null,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton(
          label: l10n.otpVerify,
          onPressed: _continue,
        ),
        const SizedBox(height: AppSpacing.md),
        if (_canRequestOtp)
          AppButton(
            label: l10n.otpResendCode,
            icon: AppIcons.refresh,
            variant: AppButtonVariant.text,
            size: AppSize.small,
            fullWidth: false,
            onPressed: _requestAnotherOtp,
          )
        else
          Text(
            l10n.otpResendIn(_secondsRemaining.toString()),
            textAlign: TextAlign.center,
            style: context.appText.bodyMedium.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
      ],
    );
  }
}
