import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/native/native_events.dart';

/// Converts native push/deep-link events into Flutter navigation and snacks.
class NativeEventCoordinator extends StatefulWidget {
  const NativeEventCoordinator({
    super.key,
    required this.bridge,
    required this.navigatorKey,
    required this.child,
  });

  final NativeEventBridge bridge;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<NativeEventCoordinator> createState() => _NativeEventCoordinatorState();
}

class _NativeEventCoordinatorState extends State<NativeEventCoordinator> {
  late final StreamSubscription<AppNativeEvent> _subscription;

  @override
  void initState() {
    super.initState();
    widget.bridge.start();
    _subscription = widget.bridge.events.listen(_handle);
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;

  void _handle(AppNativeEvent event) {
    final context = widget.navigatorKey.currentContext;
    if (context == null) return;

    if (event is DeepLinkOpenedEvent) {
      final uri = Uri.tryParse(event.url);
      final segments = uri?.pathSegments ?? <String>[];
      if (segments.isEmpty) return;
      final route = segments.length > 1
          ? '/${segments.first}/${segments.sublist(1).join('/')}'
          : '/${segments.first}';
      Navigator.of(context).pushNamed(route);
      return;
    }

    if (event is PushOpenedEvent) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            event.body.isEmpty ? event.title : '${event.title}: ${event.body}',
          ),
        ),
      );
    }
  }
}
