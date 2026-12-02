import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/core/network/api_endpoints.dart';
import 'package:customer_booking/core/network/auth_interceptor.dart';
import 'package:customer_booking/data/secure_token_store.dart';

class _CapturingRequestHandler extends RequestInterceptorHandler {
  RequestOptions? forwarded;

  @override
  void next(RequestOptions requestOptions) {
    forwarded = requestOptions;
  }
}

class _CapturingErrorHandler extends ErrorInterceptorHandler {
  DioException? forwarded;

  @override
  void next(DioException err) {
    forwarded = err;
  }
}

void main() {
  test('attaches bearer token on protected requests and skips auth endpoints',
      () async {
    final store = SecureTokenStore(enablePlatform: false);
    await store.saveToken('jwt-secret');
    final interceptor = AuthInterceptor(store);

    final protectedHandler = _CapturingRequestHandler();
    await interceptor.onRequest(
      RequestOptions(path: ApiEndpoints.myBookings),
      protectedHandler,
    );
    expect(
      protectedHandler.forwarded?.headers['Authorization'],
      'Bearer jwt-secret',
    );

    final loginHandler = _CapturingRequestHandler();
    await interceptor.onRequest(
      RequestOptions(path: ApiEndpoints.login),
      loginHandler,
    );
    expect(loginHandler.forwarded?.headers['Authorization'], isNull);
  });

  test('triggers unauthorized callback only on non-auth 401 responses', () {
    final store = SecureTokenStore(enablePlatform: false);
    var unauthorizedCalls = 0;
    final interceptor = AuthInterceptor(
      store,
      onUnauthorized: () => unauthorizedCalls++,
    );

    final loginOptions = RequestOptions(path: ApiEndpoints.login);
    interceptor.onError(
      DioException(
        requestOptions: loginOptions,
        response: Response(requestOptions: loginOptions, statusCode: 401),
      ),
      _CapturingErrorHandler(),
    );
    expect(unauthorizedCalls, 0);

    final bookingsOptions = RequestOptions(path: ApiEndpoints.myBookings);
    interceptor.onError(
      DioException(
        requestOptions: bookingsOptions,
        response: Response(requestOptions: bookingsOptions, statusCode: 401),
      ),
      _CapturingErrorHandler(),
    );
    expect(unauthorizedCalls, 1);
  });
}
