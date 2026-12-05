import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/notifications/push_notification_service.dart';
import 'package:flutter_bedrock/core/security/biometric_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TrackingAdapter implements HttpClientAdapter {
  bool closed = false;
  @override
  void close({bool force = false}) {
    closed = true;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString('{}', 200);
}

void main() {
  test(
    'disabled integrations are not registered and network resources close',
    () async {
      SharedPreferences.setMockInitialValues({});
      final adapter = TrackingAdapter();
      await configureDependencies(
        Env.fromMap(Flavor.dev, {}),
        adapter: adapter,
      );
      expect(getIt.isRegistered<PushNotificationService>(), isFalse);
      expect(getIt.isRegistered<BiometricService>(), isFalse);
      expect(getIt.isRegistered<AppDatabase>(), isFalse);
      await disposeDependencies();
      expect(adapter.closed, isTrue);
    },
  );
}
