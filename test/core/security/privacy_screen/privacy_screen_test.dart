import 'package:flutter/services.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(PrivacyScreen.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <String>[];
  late Talker talker;

  setUp(() {
    calls.clear();
    talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<PrivacyScreenMode> enableWith(Object? Function() reply) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return reply();
    });
    return PrivacyScreen(logger: AppLogger(talker: talker)).enable();
  }

  test('native protection reported: native mode', () async {
    expect(await enableWith(() => true), PrivacyScreenMode.native);
    expect(calls, ['enable']);
  });

  test('native protection unavailable: overlay mode', () async {
    expect(await enableWith(() => false), PrivacyScreenMode.overlay);
  });

  test('platform error: overlay mode with a warning', () async {
    final mode = await enableWith(
      () => throw PlatformException(code: 'boom'),
    );
    expect(mode, PrivacyScreenMode.overlay);
    expect(talker.history.map((e) => e.message).join(), contains('boom'));
  });

  test('no native handler: overlay mode with a warning', () async {
    final mode = await PrivacyScreen(
      logger: AppLogger(talker: talker),
    ).enable();
    expect(mode, PrivacyScreenMode.overlay);
    expect(talker.history, isNotEmpty);
  });
}
