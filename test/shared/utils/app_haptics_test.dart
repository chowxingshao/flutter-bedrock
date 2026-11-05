import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button_style.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> flush() => Future<void>.delayed(Duration.zero);

  test('selection() fires selectionClick', () async {
    AppHaptics.selection();
    await flush();
    expect(calls.single.method, 'HapticFeedback.vibrate');
    expect(calls.single.arguments, 'HapticFeedbackType.selectionClick');
  });

  test('longPress() fires mediumImpact', () async {
    AppHaptics.longPress();
    await flush();
    expect(calls.single.arguments, 'HapticFeedbackType.mediumImpact');
  });

  test('warning() fires warningNotification', () async {
    AppHaptics.warning();
    await flush();
    expect(calls.single.arguments, 'HapticFeedbackType.warningNotification');
  });

  test('success() fires successNotification', () async {
    AppHaptics.success();
    await flush();
    expect(calls.single.arguments, 'HapticFeedbackType.successNotification');
  });

  test('error() fires errorNotification', () async {
    AppHaptics.error();
    await flush();
    expect(calls.single.arguments, 'HapticFeedbackType.errorNotification');
  });

  test(
    'AppButtonStyle hands platform tap feedback over to AppHaptics',
    () {
      final style = AppButtonStyle.resolve(
        variant: AppButtonVariant.filled,
        tone: AppTone.primary,
        size: AppSize.medium,
        shape: AppShape.rounded,
        colors: AppColors.light,
        texts: AppTextStyles.from(AppColors.light),
      );
      expect(style.enableFeedback, false);
    },
  );
}
