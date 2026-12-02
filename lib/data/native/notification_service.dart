import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/logger/app_logger.dart';

enum NotificationPermission { authorized, denied, notDetermined, unknown }

/// Wrapper for the native notification permission channel.
///
/// The permission prompt is triggered after the first booking, not at launch.
class NotificationService {
  NotificationService({MethodChannel? channel, bool? enablePlatform})
      : _channel =
            channel ?? const MethodChannel('com.serveeasy/notifications'),
        _enablePlatform = enablePlatform ??
            (!kIsWeb &&
                (defaultTargetPlatform == TargetPlatform.iOS ||
                    defaultTargetPlatform == TargetPlatform.android));

  final MethodChannel _channel;
  final bool _enablePlatform;

  Future<NotificationPermission> requestPermission() async {
    if (!_enablePlatform) return NotificationPermission.authorized;
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestPermission') ?? false;
      return granted
          ? NotificationPermission.authorized
          : NotificationPermission.denied;
    } on PlatformException catch (error) {
      AppLogger.instance.warning(
        'Notification permission failed: ${error.code}',
        tag: 'push',
      );
      return NotificationPermission.denied;
    } on MissingPluginException catch (_) {
      return NotificationPermission.authorized;
    }
  }

  Future<NotificationPermission> status() async {
    if (!_enablePlatform) return NotificationPermission.authorized;
    try {
      final value = await _channel.invokeMethod<String>('getStatus');
      return switch (value) {
        'authorized' ||
        'provisional' ||
        'ephemeral' =>
          NotificationPermission.authorized,
        'denied' => NotificationPermission.denied,
        'notDetermined' => NotificationPermission.notDetermined,
        _ => NotificationPermission.unknown,
      };
    } on PlatformException catch (error) {
      AppLogger.instance
          .warning('Notification status failed: ${error.code}', tag: 'push');
      return NotificationPermission.unknown;
    } on MissingPluginException catch (_) {
      return NotificationPermission.authorized;
    }
  }

  Future<NotificationPermission> ensurePermission() async {
    final current = await status();
    if (current == NotificationPermission.notDetermined) {
      return requestPermission();
    }
    return current;
  }

  Future<void> showBookingNotification({
    required String bookingId,
    required String title,
    required String body,
    String type = 'status_changed',
    Duration delay = Duration.zero,
  }) async {
    if (!_enablePlatform) return;
    final trimmedTitle = title.trim();
    final trimmedBody = body.trim();
    if (trimmedTitle.isEmpty || trimmedBody.isEmpty) return;

    try {
      await _channel.invokeMethod<void>('showNotification', {
        'booking_id': bookingId,
        'title': trimmedTitle,
        'body': trimmedBody,
        'type': type,
        'deep_link': 'serveeasy://bookings/$bookingId',
        'delay_seconds': delay.inSeconds < 0 ? 0 : delay.inSeconds,
      });
    } on PlatformException catch (error) {
      AppLogger.instance.warning(
        'Could not show notification: ${error.code}',
        tag: 'push',
      );
    } on MissingPluginException catch (_) {
      // Non-iOS/Android host or unit test.
    }
  }

  Future<void> openSettings() async {
    if (!_enablePlatform) return;
    try {
      await _channel.invokeMethod<void>('openSettings');
    } on PlatformException catch (error) {
      AppLogger.instance
          .warning('Could not open Settings: ${error.code}', tag: 'push');
    } on MissingPluginException catch (_) {
      // Non-iOS host or unit test.
    }
  }
}
