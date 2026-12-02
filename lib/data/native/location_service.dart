import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/errors/failure.dart';
import '../../core/logger/app_logger.dart';

/// `{ lat, lng }` returned by the Swift Core Location module.
typedef Coordinates = ({double lat, double lng});

/// Thin Dart wrapper around the native location channel.
///
/// Location is optional: failures degrade to a known fallback coordinate so
/// sorting/UI never hard-fails just because permission was denied.
class LocationService {
  LocationService({MethodChannel? channel, bool? enablePlatform})
      : _channel = channel ?? const MethodChannel('com.serveeasy/location'),
        _enablePlatform = enablePlatform ??
            (kIsWeb ? false : defaultTargetPlatform == TargetPlatform.iOS);

  final MethodChannel _channel;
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
}
