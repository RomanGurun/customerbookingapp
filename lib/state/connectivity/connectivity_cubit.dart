import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/connectivity/connectivity_service.dart';

class ConnectivityCubit extends Cubit<bool> {
  ConnectivityCubit(this._service) : super(true);

  final ConnectivityService _service;
  StreamSubscription<bool>? _subscription;

  void start() {
    _subscription ??= _service.onConnectionChanged.listen(emit);
    _service.isOnline.then(emit);
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}
