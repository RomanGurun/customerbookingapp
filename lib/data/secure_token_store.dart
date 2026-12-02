import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/errors/failure.dart';
import '../core/logger/app_logger.dart';

/// JWT storage backed by native platform security (Swift Keychain on iOS,
/// Android KeyStore on Android).
///
/// On non-mobile targets (and in unit tests with `enablePlatform: false`), a
/// memory-only fallback is used. Nothing is ever written to plain storage.
class SecureTokenStore {
  SecureTokenStore({MethodChannel? channel, bool? enablePlatform})
      : _channel = channel ?? const MethodChannel('com.serveeasy/keychain'),
        _enablePlatform = enablePlatform ?? _isMobilePlatform;

  static bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  final MethodChannel _channel;
  final bool _enablePlatform;
  String? _memoryToken;

  Future<void> saveToken(String token) async {
    _memoryToken = token;
    if (!_enablePlatform) return;
    try {
      await _channel
          .invokeMethod<void>('saveToken', <String, dynamic>{'token': token});
    } on PlatformException catch (error) {
      AppLogger.instance
          .error('Keychain save failed', tag: 'keychain', error: error.code);
      throw Failure.fromCode(
          error.code, error.message ?? 'Keychain save failed');
    }
  }

  Future<String?> readToken() async {
    if (!_enablePlatform) return _memoryToken;
    try {
      final value = await _channel.invokeMethod<String>('readToken');
      _memoryToken = value;
      return value;
    } on PlatformException catch (error) {
      AppLogger.instance
          .error('Keychain read failed', tag: 'keychain', error: error.code);
      throw Failure.fromCode(
          error.code, error.message ?? 'Keychain read failed');
    }
  }

  Future<void> deleteToken() async {
    _memoryToken = null;
    if (!_enablePlatform) return;
    try {
      await _channel.invokeMethod<void>('deleteToken');
    } on PlatformException catch (error) {
      AppLogger.instance
          .error('Keychain delete failed', tag: 'keychain', error: error.code);
      throw Failure.fromCode(
          error.code, error.message ?? 'Keychain delete failed');
    }
  }
}
