import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kart_app/core/network/api_error.dart';

DioException _error(int status, Object? data) {
  final options = RequestOptions(path: '/test');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: options, statusCode: status, data: data),
  );
}

void main() {
  test('a 5xx never shows the server text', () {
    for (final status in [500, 502, 503]) {
      for (final data in [
        {'message': 'Server Error'},
        {
          'errors': {
            'x': ['trace'],
          },
        },
        '<html>Server Error</html>',
        null,
      ]) {
        expect(getErrorMessage(_error(status, data), fallback: 'fallback'),
            serverErrorMessage);
      }
    }
  });

  test('validation and explicit messages are kept below 500', () {
    expect(
      getErrorMessage(_error(422, {
        'message': 'The given data was invalid.',
        'errors': {
          'email': ['Email invalide.'],
        },
      })),
      'Email invalide.',
    );
    expect(getErrorMessage(_error(403, {'message': 'Refusé.'})), 'Refusé.');
    expect(
        getErrorMessage(_error(418, null), fallback: 'fallback'), 'fallback');
  });
}
