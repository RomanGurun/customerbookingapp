import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A single provider pin rendered by the native MapKit view.
class NativeMapPin {
  const NativeMapPin({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.subtitle,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
  final String? subtitle;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'lat': lat,
        'lng': lng,
        if (subtitle != null) 'subtitle': subtitle,
      };
}

/// Embeds the Swift MKMapView registered as `com.serveeasy/map`.
///
/// Non-iOS targets get a labelled placeholder because the assessment is
/// iOS-only. Pin taps are forwarded over a per-view method channel.
class NativeMapView extends StatefulWidget {
  const NativeMapView({
    super.key,
    required this.lat,
    required this.lng,
    this.pins = const <NativeMapPin>[],
    this.title,
    this.height = 220,
    this.onPinTap,
  });

  final double lat;
  final double lng;
  final List<NativeMapPin> pins;
  final String? title;
  final double height;
  final ValueChanged<String>? onPinTap;

  @override
  State<NativeMapView> createState() => _NativeMapViewState();
}

class _NativeMapViewState extends State<NativeMapView> {
  MethodChannel? _channel;

  Map<String, dynamic> get _params => <String, dynamic>{
        'lat': widget.lat,
        'lng': widget.lng,
        'title': widget.title ?? 'ServeEasy provider',
        'providers': widget.pins.map((pin) => pin.toJson()).toList(),
      };

  String get _pinSignature =>
      widget.pins.map((pin) => '${pin.id}:${pin.lat}:${pin.lng}').join('|');

  @override
  void didUpdateWidget(covariant NativeMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pinSignature !=
        oldWidget.pins
            .map((pin) => '${pin.id}:${pin.lat}:${pin.lng}')
            .join('|')) {
      _pushPins();
    }
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }

  void _onPlatformViewCreated(int id) {
    final channel = MethodChannel('com.serveeasy/map_$id');
    channel.setMethodCallHandler(_onCall);
    _channel = channel;
    _pushPins();
  }

  Future<void> _onCall(MethodCall call) async {
    if (call.method != 'pinTapped') return;
    final arguments = call.arguments;
    if (arguments is! Map) return;
    final id = arguments['id']?.toString();
    if (id != null) widget.onPinTap?.call(id);
  }

  Future<void> _pushPins() async {
    try {
      await _channel?.invokeMethod<void>('updatePins', _params);
    } on MissingPluginException catch (_) {
      // The platform view is not mounted yet; creation params will apply.
    } on PlatformException catch (error) {
      debugPrint('Map pin update failed: ${error.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.pins.isEmpty
        ? 'Map showing one provider'
        : 'Map showing ${widget.pins.length} nearby providers';
    return Semantics(
      label: label,
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: kIsWeb || defaultTargetPlatform != TargetPlatform.iOS
            ? _PlaceholderMap(title: widget.title, pins: widget.pins)
            : UiKitView(
                viewType: 'com.serveeasy/map',
                creationParams: _params,
                creationParamsCodec: const StandardMessageCodec(),
                onPlatformViewCreated: _onPlatformViewCreated,
              ),
      ),
    );
  }
}

class _PlaceholderMap extends StatelessWidget {
  const _PlaceholderMap({this.title, required this.pins});

  final String? title;
  final List<NativeMapPin> pins;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(12),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.map_outlined, size: 40),
            const SizedBox(height: 8),
            Text(title ?? 'Map preview'),
            if (pins.isNotEmpty)
              Text(
                '${pins.length} provider${pins.length == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
