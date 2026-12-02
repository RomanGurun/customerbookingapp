import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:customer_booking/data/native/location_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.serveeasy/location');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'currentLocation') {
        return <num>[51.5072, -0.1276];
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('parses native coordinates', () async {
    final service = LocationService(channel: channel, enablePlatform: true);

    final coords = await service.current();

    expect(coords, isNotNull);
    expect(coords!.lat, 51.5072);
    expect(coords.lng, -0.1276);
  });

  test('falls back when permission is denied', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(
        code: 'PERMISSION_DENIED',
        message: 'Location access is disabled',
      );
    });
    final service = LocationService(channel: channel, enablePlatform: true);

    final coords = await service.current();

    expect(coords, LocationService.fallback);
  });
}
