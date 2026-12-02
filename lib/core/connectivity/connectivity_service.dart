import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';

/// Exposes connectivity as a simple online/offline stream.
class ConnectivityService {
  ConnectivityService({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  Stream<bool> get onConnectionChanged =>
      _connectivity.onConnectivityChanged.map(_isOnline).handleError(
            (_) {},
            test: (error) => error is MissingPluginException,
          );

  Future<bool> get isOnline async {
    try {
      return _isOnline(await _connectivity.checkConnectivity());
    } on MissingPluginException {
      return true;
    }
  }

  bool _isOnline(List<ConnectivityResult> results) =>
      results.isNotEmpty &&
      results.any((result) => result != ConnectivityResult.none);
}
