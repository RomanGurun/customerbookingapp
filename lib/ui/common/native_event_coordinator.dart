import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/logger/app_logger.dart';
import '../../data/native/native_events.dart';
import '../../data/repository.dart';
import '../../state/session/session_cubit.dart';
import '../../state/session/session_state.dart';

/// Converts native push/deep-link events into Flutter navigation and snacks.
class NativeEventCoordinator extends StatefulWidget {
  const NativeEventCoordinator({
    super.key,
    required this.bridge,
    required this.navigatorKey,
    required this.child,
    this.currentRouteName,
  });

  final NativeEventBridge bridge;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  final String? Function()? currentRouteName;

  @override
  State<NativeEventCoordinator> createState() => _NativeEventCoordinatorState();
}

class _NativeEventCoordinatorState extends State<NativeEventCoordinator> {
  late final StreamSubscription<AppNativeEvent> _subscription;
  String? _pendingRoute;
  String? _pendingPushToken;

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
  Widget build(BuildContext context) {
    return BlocListener<SessionCubit, SessionState>(
      listener: (context, state) {
        if (state.status == SessionStatus.authenticated) {
          final pendingToken = _pendingPushToken;
          if (pendingToken != null) {
            _pendingPushToken = null;
            unawaited(_registerDevice(context, pendingToken));
          }
          final pendingRoute = _pendingRoute;
          if (pendingRoute != null) {
            _pendingRoute = null;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              widget.navigatorKey.currentState?.pushNamed(pendingRoute);
            });
          }
        }
      },
      child: widget.child,
    );
  }

  void _handle(AppNativeEvent event) {
    final context = widget.navigatorKey.currentContext;
    if (context == null) return;

    switch (event) {
      case PushTokenEvent(:final token):
        if (context.read<SessionCubit>().state.isAuthenticated) {
          unawaited(_registerDevice(context, token));
        } else {
          _pendingPushToken = token;
        }

      case PushOpenedEvent(:final bookingId, :final title, :final body):
        _openBooking(
          context,
          bookingId,
          fallbackMessage: body.isEmpty ? title : '$title: $body',
        );

      case PushReceivedEvent(:final bookingId, :final title, :final body):
        _showMessage(
          context,
          body.isEmpty ? title : '$title: $body',
          bookingId: bookingId,
        );

      case DeepLinkOpenedEvent(:final url, :final bookingId):
        _openBooking(context, bookingId, fallbackUrl: url);

      case PushRegistrationFailedEvent(:final message):
        AppLogger.instance.warning(message, tag: 'push');

      case UnknownNativeEvent(:final type):
        AppLogger.instance.debug('Unhandled native event $type', tag: 'native');
    }
  }

  Future<void> _registerDevice(BuildContext context, String token) async {
    final repository = context.read<Repository>();
    try {
      await repository.registerDevice(token);
      AppLogger.instance.info('Push token registered', tag: 'push');
    } on Object catch (error) {
      AppLogger.instance
          .warning('Push token registration failed: $error', tag: 'push');
    }
  }

  void _openBooking(
    BuildContext context,
    String? bookingId, {
    String fallbackUrl = '',
    String fallbackMessage = '',
  }) {
    final route =
        bookingId != null ? '/bookings/$bookingId' : _routeFromUrl(fallbackUrl);

    if (route == null) {
      if (fallbackMessage.isNotEmpty) _showMessage(context, fallbackMessage);
      return;
    }

    final session = context.read<SessionCubit>().state;
    if (session.status == SessionStatus.unknown) {
      // Cold-start launch before session check finishes: defer until resolved.
      _pendingRoute = route;
      return;
    }
    if (!session.isAuthenticated) {
      _pendingRoute = route;
      widget.navigatorKey.currentState?.pushNamed('/login');
      return;
    }
    if (widget.currentRouteName?.call() == route) return;
    widget.navigatorKey.currentState?.pushNamed(route);
  }

  String? _routeFromUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;

    if (uri.host == 'bookings' && uri.pathSegments.isNotEmpty) {
      return '/bookings/${uri.pathSegments.first}';
    }
    if (uri.pathSegments.length >= 2) {
      return '/${uri.pathSegments.first}/${uri.pathSegments[1]}';
    }
    if (uri.pathSegments.length == 1) {
      return '/${uri.pathSegments.first}';
    }
    return null;
  }

  void _showMessage(
    BuildContext context,
    String message, {
    String? bookingId,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final targetRoute = bookingId != null && bookingId.isNotEmpty
        ? '/bookings/$bookingId'
        : null;
    final canOpen =
        targetRoute != null && widget.currentRouteName?.call() != targetRoute;
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: canOpen
              ? SnackBarAction(
                  label: 'View',
                  onPressed: () => _openBooking(context, bookingId),
                )
              : null,
        ),
      );
  }
}
