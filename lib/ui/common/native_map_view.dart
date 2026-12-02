import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Embeds the Swift MKMapView registered as `com.serveeasy/map`.
/// Other platforms get a labelled placeholder because the assessment is iOS-only.
class NativeMapView extends StatelessWidget {
  const NativeMapView({
    super.key,
    required this.lat,
    required this.lng,
    this.title,
    this.height = 180,
  });

  final double lat;
  final double lng;
  final String? title;
  final double height;

  @override
  Widget build(BuildContext context) {
    final params = <String, dynamic>{
      'lat': lat,
      'lng': lng,
      'title': title ?? 'ServeEasy provider',
    };
    return Semantics(
      label: 'Map showing $lat, $lng',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS
            ? _PlaceholderMap(title: title)
            : UiKitView(
                viewType: 'com.serveeasy/map',
                creationParams: params,
                creationParamsCodec: const StandardMessageCodec(),
              ),
      ),
    );
  }
}

class _PlaceholderMap extends StatelessWidget {
  const _PlaceholderMap({this.title});

  final String? title;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.map_outlined, size: 48),
          const SizedBox(height: 8),
          Text(title ?? 'Map preview'),
        ],
      ),
    );
  }
}
