import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_test/flutter_test.dart';

class _Refresher implements SessionRefresher {
  @override
  Future<void> refresh() async {}
}

void main() {
  group('SessionRefreshBridge', () {
    test('register makes the refresher current; unregister removes it', () {
      final bridge = SessionRefreshBridge();
      final refresher = _Refresher();
      final unregister = bridge.register(refresher);
      expect(bridge.current, same(refresher));
      unregister();
      expect(bridge.current, isNull);
    });

    test('a stale unregister does not remove a newer refresher', () {
      final bridge = SessionRefreshBridge();
      final first = bridge.register(_Refresher());
      final second = _Refresher();
      bridge.register(second);
      first();
      expect(bridge.current, same(second));
    });
  });

  test('isTransientFailure separates connectivity and server faults', () {
    expect(isTransientFailure(const NetworkException('x')), isTrue);
    expect(isTransientFailure(const TimeoutException('x')), isTrue);
    expect(isTransientFailure(const CancelledException('x')), isTrue);
    expect(isTransientFailure(const ServerException('x')), isTrue);
    expect(isTransientFailure(const MaintenanceException('x')), isTrue);
    expect(isTransientFailure(const UnauthorizedException('x')), isFalse);
    expect(isTransientFailure(const ForbiddenException('x')), isFalse);
    expect(isTransientFailure(const NotFoundException('x')), isFalse);
    expect(isTransientFailure(const UnknownException('x')), isFalse);
  });
}
