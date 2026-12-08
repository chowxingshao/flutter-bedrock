import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/reachability_interceptor.dart';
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

  test(
    'the reachability check wraps connectivity and joins the Dio chain',
    () async {
      SharedPreferences.setMockInitialValues({});
      await configureDependencies(
        Env.fromMap(Flavor.dev, {}),
        adapter: TrackingAdapter(),
      );
      expect(
        getIt<ConnectivityService>(),
        isA<ReachabilityConnectivityService>(),
      );
      // Dio keeps its own built-in interceptor at index 0, so assert order
      // relative to the interceptors buildInterceptors adds.
      final interceptors = getIt<Dio>().interceptors;
      final reachabilityIndex = interceptors.indexWhere(
        (i) => i is ReachabilityInterceptor,
      );
      final authIndex = interceptors.indexWhere((i) => i is AuthInterceptor);
      expect(reachabilityIndex, isNonNegative);
      expect(reachabilityIndex, lessThan(authIndex));
      await disposeDependencies();
    },
  );

  test('turned off, connectivity is interface-level only', () async {
    SharedPreferences.setMockInitialValues({});
    await configureDependencies(
      Env.fromMap(Flavor.dev, {'ENABLE_REACHABILITY_CHECK': 'false'}),
      adapter: TrackingAdapter(),
    );
    expect(
      getIt<ConnectivityService>(),
      isNot(isA<ReachabilityConnectivityService>()),
    );
    expect(
      getIt<Dio>().interceptors.whereType<ReachabilityInterceptor>(),
      isEmpty,
    );
    await disposeDependencies();
  });
}
