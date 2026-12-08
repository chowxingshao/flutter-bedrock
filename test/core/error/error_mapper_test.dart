import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/error/error_mapper.dart';
import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sample API details.fields becomes typed validation fields', () {
    final options = RequestOptions(path: '/items');
    final error = mapDioException(
      DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: options,
          statusCode: 422,
          data: {
            'code': 'VALIDATION_ERROR',
            'details': {
              'fields': {'name': 'BLOCKED'},
            },
          },
        ),
      ),
    );
    expect((error as ValidationException).errors, {
      'name': ['BLOCKED'],
    });
  });

  final requestOptions = RequestOptions(path: '/x');

  DioException badResponse(int status, {dynamic data}) => DioException(
    requestOptions: requestOptions,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: requestOptions,
      statusCode: status,
      data: data,
    ),
  );

  group('mapDioException', () {
    test('maps connect timeout to TimeoutException', () {
      final e = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionTimeout,
      );
      expect(mapDioException(e), isA<TimeoutException>());
    });

    test('maps connection error to NetworkException', () {
      final e = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionError,
      );
      expect(mapDioException(e), isA<NetworkException>());
    });

    test('maps 401 to UnauthorizedException', () {
      expect(mapDioException(badResponse(401)), isA<UnauthorizedException>());
    });

    test('maps 404 to NotFoundException', () {
      expect(mapDioException(badResponse(404)), isA<NotFoundException>());
    });

    test('maps 422 to ValidationException with field errors', () {
      final result = mapDioException(
        badResponse(
          422,
          data: {
            'errors': {
              'email': ['is required'],
            },
          },
        ),
      );
      expect(result, isA<ValidationException>());
      expect(
        (result as ValidationException).errors['email'],
        ['is required'],
      );
    });

    test('maps 500 to ServerException carrying the status code', () {
      final result = mapDioException(badResponse(500));
      expect(result, isA<ServerException>());
      expect((result as ServerException).statusCode, 500);
    });

    test('extracts backend message from a message/detail body', () {
      final result = mapDioException(
        badResponse(500, data: {'detail': 'boom'}),
      );
      expect(result.message, 'boom');
    });

    test(
      'falls back to an "error" field when "message"/"detail" are absent',
      () {
        final result = mapDioException(
          badResponse(500, data: {'error': 'boom'}),
        );
        expect(result.message, 'boom');
      },
    );
  });

  test('a pin mismatch maps to CertificatePinningException', () {
    final options = RequestOptions(path: '/x');
    for (final type in [
      DioExceptionType.unknown,
      DioExceptionType.connectionError,
    ]) {
      final error = mapDioException(
        DioException(
          requestOptions: options,
          type: type,
          error: const CertificatePinMismatch(
            host: 'api.example.com',
            receivedPin: 'abc=',
          ),
        ),
      );
      expect(error, isA<CertificatePinningException>(), reason: '$type');
      expect(error.message, isNot(contains('abc=')));
    }
  });
}
