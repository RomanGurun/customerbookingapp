import 'package:dio/dio.dart';

import '../../data/secure_token_store.dart';
import '../logger/app_logger.dart';
import 'api_endpoints.dart';

/// Attaches the JWT from the native Keychain to every protected request.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._tokenStore, {this.onUnauthorized});

  final SecureTokenStore _tokenStore;
  final void Function()? onUnauthorized;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.path == ApiEndpoints.login ||
        options.path == ApiEndpoints.register) {
      handler.next(options);
      return;
    }

    try {
      final token = await _tokenStore.readToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    } on Object catch (error) {
      // Never log the token itself.
      AppLogger.instance.warning('Token read failed: $error', tag: 'auth');
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final path = err.requestOptions.path;
    final isAuthEndpoint =
        path == ApiEndpoints.login || path == ApiEndpoints.register;
    if (err.response?.statusCode == 401 && !isAuthEndpoint) {
      AppLogger.instance.info('Received 401, signing user out', tag: 'auth');
      onUnauthorized?.call();
    }
    handler.next(err);
  }
}
