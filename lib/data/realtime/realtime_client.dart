import 'dart:async';
import 'dart:convert';
import 'dart:math';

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
  WebSocketRealtimeClient(
    this._url, {
    Random? random,
    Stream<bool>? connectivityStream,
  }) : _random = random ?? Random() {
    if (connectivityStream != null) {
      _connectivitySub = connectivityStream.listen((online) {
        if (online && _shouldReconnect && _channel == null && !_connecting) {
          _attempt = 0;
          unawaited(connect());
        }
      });
    }
  }

  final String _url;
  final Random _random;
  final StreamController<BookingStatusEvent> _controller =
      StreamController<BookingStatusEvent>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  StreamSubscription<bool>? _connectivitySub;
  Timer? _reconnectTimer;
  bool _shouldReconnect = true;
  bool _connecting = false;
  int _attempt = 0;

  @override
  Stream<BookingStatusEvent> get events => _controller.stream;

  @override
  Future<void> connect() async {
    if (_connecting || _channel != null || !_shouldReconnect) return;
    _connecting = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    try {
      final channel = WebSocketChannel.connect(Uri.parse(_url));
      _channel = channel;
      _subscription = channel.stream.listen(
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
      await channel.ready;
      _attempt = 0;
      _connecting = false;
      AppLogger.instance.info('WebSocket connected', tag: 'ws');
    } on Object catch (error) {
      _connecting = false;
      AppLogger.instance.warning('WebSocket connect failed: $error', tag: 'ws');
      _scheduleReconnect();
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

  void _scheduleReconnect() {
    unawaited(_subscription?.cancel());
    _subscription = null;
    _channel = null;
    if (!_shouldReconnect || (_reconnectTimer?.isActive ?? false)) return;

    final exponent = _attempt > 5 ? 5 : _attempt;
    final baseMs = 500 * (1 << exponent);
    final jitterMs = _random.nextInt(baseMs ~/ 4 + 1);
    _attempt++;
    _reconnectTimer = Timer(Duration(milliseconds: baseMs + jitterMs), () {
      _reconnectTimer = null;
      if (_shouldReconnect) unawaited(connect());
    });
  }

  @override
  Future<void> disconnect() async {
    _shouldReconnect = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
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

  void dispose() {
    unawaited(_connectivitySub?.cancel());
    _controller.close();
  }
}
