import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/logger/app_logger.dart';

/// Events pushed from Swift (APNs, device token and deep links).
sealed class AppNativeEvent {
  const AppNativeEvent();
}

class PushOpenedEvent extends AppNativeEvent {
  const PushOpenedEvent({
    required this.type,
    required this.bookingId,
    required this.title,
    required this.body,
  });

  final String type;
  final String? bookingId;
  final String title;
  final String body;
}

class PushReceivedEvent extends AppNativeEvent {
  const PushReceivedEvent({
    required this.type,
    required this.bookingId,
    required this.title,
    required this.body,
  });

  final String type;
  final String? bookingId;
  final String title;
  final String body;
}

class DeepLinkOpenedEvent extends AppNativeEvent {
  const DeepLinkOpenedEvent({required this.url, required this.bookingId});

  final String url;
  final String? bookingId;
}

class PushTokenEvent extends AppNativeEvent {
  const PushTokenEvent(this.token);

  final String token;
}

class PushRegistrationFailedEvent extends AppNativeEvent {
  const PushRegistrationFailedEvent(this.message);

  final String message;
}

class UnknownNativeEvent extends AppNativeEvent {
  const UnknownNativeEvent(this.type);

  final String type;
}

class NativeEventBridge {
  NativeEventBridge({EventChannel? channel, bool? enablePlatform})
      : _channel = channel ?? const EventChannel('com.serveeasy/events'),
        _enablePlatform = enablePlatform ??
            (!kIsWeb &&
                (defaultTargetPlatform == TargetPlatform.iOS ||
                    defaultTargetPlatform == TargetPlatform.android));

  final EventChannel _channel;
  final bool _enablePlatform;
  final StreamController<AppNativeEvent> _controller =
      StreamController<AppNativeEvent>.broadcast();

  Stream<AppNativeEvent> get events => _controller.stream;

  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    if (!_enablePlatform) return;
    _channel
        .receiveBroadcastStream()
        .listen(_onData, onError: _onError, cancelOnError: false);
  }

  static AppNativeEvent parse(Object? raw) {
    final map = Map<String, dynamic>.from(raw as Map);
    final type = map['native_event'] as String? ?? 'unknown';
    final aps = map['aps'] is Map
        ? Map<String, dynamic>.from(map['aps'] as Map)
        : <String, dynamic>{};
    final alert = aps['alert'] is Map
        ? Map<String, dynamic>.from(aps['alert'] as Map)
        : <String, dynamic>{};

    final title =
        _string(alert['title']) ?? _string(map['title']) ?? 'Booking update';
    final body = _string(alert['body']) ?? _string(map['body']) ?? '';

    switch (type) {
      case 'notification_opened':
        return PushOpenedEvent(
          type: (map['type'] as String?) ??
              (map['booking_id'] != null
                  ? 'booking_confirmed'
                  : 'notification'),
          bookingId: _string(map['booking_id']),
          title: title,
          body: body,
        );
      case 'notification_received':
        return PushReceivedEvent(
          type: (map['type'] as String?) ?? 'notification',
          bookingId: _string(map['booking_id']),
          title: title,
          body: body,
        );
      case 'deep_link_opened':
        return DeepLinkOpenedEvent(
          url: _string(map['url']) ?? '',
          bookingId: _string(map['booking_id']),
        );
      case 'push_token':
        final token = _string(map['token']);
        if (token == null || token.isEmpty) {
          return const UnknownNativeEvent('push_token');
        }
        return PushTokenEvent(token);
      case 'push_registration_failed':
        return PushRegistrationFailedEvent(
          _string(map['message']) ?? 'Could not register for notifications',
        );
      default:
        return UnknownNativeEvent(type);
    }
  }

  void _onData(Object? raw) {
    try {
      _controller.add(parse(raw));
    } on Object catch (error) {
      AppLogger.instance.warning('Ignored native event: $error', tag: 'native');
    }
  }

  void _onError(Object error) {
    AppLogger.instance
        .warning('Native event stream error: $error', tag: 'native');
  }

  Future<void> dispose() => _controller.close();
}

String? _string(Object? value) => value?.toString();
