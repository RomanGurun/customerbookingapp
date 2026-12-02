import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/errors/failure.dart';
import '../../core/logger/app_logger.dart';

/// `{ lat, lng }` returned by the Swift Core Location module.
typedef Coordinates = ({double lat, double lng});

/// Thin Dart wrapper around the native location channels.
///
/// A single fix comes over the method channel. The nearby map listens to the
/// event channel and cancels the subscription in `dispose`, which stops the
/// native updates and saves battery when the map is closed.
class LocationService {
  LocationService(
      {MethodChannel? channel,
      EventChannel? updatesChannel,
      bool? enablePlatform})
      : _channel = channel ?? const MethodChannel('com.serveeasy/location'),
        _updatesChannel = updatesChannel ??
            const EventChannel('com.serveeasy/location_updates'),
        _enablePlatform = enablePlatform ??
            (!kIsWeb &&
                (defaultTargetPlatform == TargetPlatform.iOS ||
                    defaultTargetPlatform == TargetPlatform.android));

  final MethodChannel _channel;
  final EventChannel _updatesChannel;
  final bool _enablePlatform;

  static const Coordinates fallback = (lat: 51.5072, lng: -0.1276);

  Future<Coordinates?> current() async {
    if (!_enablePlatform) return fallback;
    try {
      final raw = await _channel.invokeListMethod<num>('currentLocation');
      if (raw == null || raw.length < 2) {
        throw const PlatformFailure(
          'LOCATION_UNAVAILABLE',
          'Location response was incomplete',
        );
      }
      return (lat: raw[0].toDouble(), lng: raw[1].toDouble());
    } on PlatformException catch (error) {
      AppLogger.instance.warning(
        'Location channel failed: ${error.code}',
        tag: 'location',
      );
      return fallback;
    } on MissingPluginException catch (_) {
      AppLogger.instance
          .warning('Location channel is not registered', tag: 'location');
      return fallback;
    } on Failure catch (error) {
      AppLogger.instance.warning('$error', tag: 'location');
      return fallback;
    }
  }

  /// Continuous updates while the nearby map is visible.
  ///
  /// Errors (denied/restricted/unavailable) are logged and terminate the
  /// stream; the screen keeps showing the last known/fallback area.
  Stream<Coordinates> watch() {
    if (!_enablePlatform) {
      return Stream<Coordinates>.value(fallback);
    }
    return _updatesChannel.receiveBroadcastStream().map((raw) {
      final values = (raw as List<Object?>).cast<num>();
      return (lat: values[0].toDouble(), lng: values[1].toDouble());
    }).handleError((Object error) {
      final code = error is PlatformException ? error.code : 'LOCATION_ERROR';
      AppLogger.instance.warning(
        'Location stream stopped: $code',
        tag: 'location',
      );
    });
  }

  /// Explicit stop, safe to call from `dispose` as a belt-and-braces measure.
  Future<void> stop() async {
    if (!_enablePlatform) return;
    try {
      await _channel.invokeMethod<void>('stopUpdates');
    } on PlatformException catch (error) {
      AppLogger.instance.warning(
        'Could not stop location updates: ${error.code}',
        tag: 'location',
      );
    } on MissingPluginException catch (_) {
      // Non-iOS host or unit test.
    }
  }
}
