import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/logger/app_logger.dart';
import 'booking_event.dart';

abstract class RealtimeClient {
  Stream<BookingStatusEvent> get events;
  Future<void> connect();
  Future<void> disconnect();
  void emit(BookingStatusEvent event);
}

/// In-app WebSocket simulator used by the mock flavour.
class MockRealtimeClient implements RealtimeClient {
  final StreamController<BookingStatusEvent> _controller =
      StreamController<BookingStatusEvent>.broadcast();

  @override
  Stream<BookingStatusEvent> get events => _controller.stream;

  @override
  Future<void> connect() async {
    AppLogger.instance.info('Mock WebSocket connected', tag: 'ws');
  }

  @override
  Future<void> disconnect() async {
    AppLogger.instance.info('Mock WebSocket disconnected', tag: 'ws');
  }

  @override
  void emit(BookingStatusEvent event) => _controller.add(event);

  void dispose() => _controller.close();
}

/// Real client with exponential backoff and jitter after a network drop.
class WebSocketRealtimeClient implements RealtimeClient {
  WebSocketRealtimeClient(this._url);

  final String _url;
  final StreamController<BookingStatusEvent> _controller =
      StreamController<BookingStatusEvent>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  bool _shouldReconnect = true;
  bool _connecting = false;
  int _attempt = 0;

  @override
  Stream<BookingStatusEvent> get events => _controller.stream;

  @override
  Future<void> connect() async {
    if (_connecting || _channel != null || !_shouldReconnect) return;
    _connecting = true;
    try {
      _channel = WebSocketChannel.connect(Uri.parse(_url));
      _subscription = _channel!.stream.listen(
        _onData,
        onError: (Object error) {
          AppLogger.instance.warning('WebSocket error: $error', tag: 'ws');
          _scheduleReconnect();
        },
        onDone: () {
          AppLogger.instance.info('WebSocket closed', tag: 'ws');
          _scheduleReconnect();
        },
      );
      _attempt = 0;
      AppLogger.instance.info('WebSocket connected', tag: 'ws');
    } on Object catch (error) {
      AppLogger.instance.warning('WebSocket connect failed: $error', tag: 'ws');
      _scheduleReconnect();
    } finally {
      _connecting = false;
    }
  }

  void _onData(dynamic raw) {
    try {
      final decoded = jsonDecode(raw as String) as Map<String, dynamic>;
      _controller.add(BookingStatusEvent.fromJson(decoded));
    } on Object catch (error) {
      AppLogger.instance
          .warning('Ignored bad WebSocket payload: $error', tag: 'ws');
    }
  }

  Future<void> _scheduleReconnect() async {
    await _subscription?.cancel();
    _subscription = null;
    _channel = null;
    if (!_shouldReconnect) return;

    final exponent = _attempt > 5 ? 5 : _attempt;
    final milliseconds = 500 * (1 << exponent);
    _attempt++;
    await Future<void>.delayed(Duration(milliseconds: milliseconds));
    if (_shouldReconnect) await connect();
  }

  @override
  Future<void> disconnect() async {
    _shouldReconnect = false;
    await _subscription?.cancel();
    await _channel?.sink.close();
    _subscription = null;
    _channel = null;
  }

  @override
  void emit(BookingStatusEvent event) {
    AppLogger.instance
        .debug('Real client does not emit mock events', tag: 'ws');
  }

  void dispose() => _controller.close();
}
