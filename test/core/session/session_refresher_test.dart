import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/error/error_mapper.dart';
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

  group('isTransientFailure for answers without a status class', () {
    final request = RequestOptions(path: '/auth/refresh');
    AppException status(int code) => mapDioException(
      DioException.badResponse(
        statusCode: code,
        requestOptions: request,
        response: Response<dynamic>(requestOptions: request, statusCode: code),
      ),
    );

    test('a connection dropped before any response is transient', () {
      final dropped = mapDioException(
        DioException(
          requestOptions: request,
          error: 'Connection closed before full header was received',
        ),
      );
      expect(dropped, isA<UnknownException>());
      expect(isTransientFailure(dropped), isTrue);
    });

    test('408 and 429 are transient', () {
      expect(status(408), isA<UnknownException>());
      expect(isTransientFailure(status(408)), isTrue);
      expect(isTransientFailure(status(429)), isTrue);
    });

    test('any other 4xx is an answer', () {
      expect(isTransientFailure(status(400)), isFalse);
      expect(status(400), isA<ValidationException>());
      expect(isTransientFailure(status(418)), isFalse);
      final unknownWithResponse = UnknownException(
        'x',
        cause: DioException(
          requestOptions: request,
          response: Response<dynamic>(requestOptions: request, statusCode: 400),
        ),
      );
      expect(isTransientFailure(unknownWithResponse), isFalse);
    });

    test('an UnknownException not caused by Dio is not transient', () {
      expect(
        isTransientFailure(
          const UnknownException('x', cause: FormatException('bad body')),
        ),
        isFalse,
      );
    });
  });

  test('a pin failure during refresh is transient, so the session stays', () {
    expect(
      isTransientFailure(const CertificatePinningException('x')),
      isTrue,
    );
  });
}
