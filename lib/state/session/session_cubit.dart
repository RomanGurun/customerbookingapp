import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/auth/unauthorized_bus.dart';
import '../../core/errors/failure.dart';
import '../../data/local/hive_cache.dart';
import '../../data/models/user.dart';
import '../../data/repository.dart';
import '../../data/secure_token_store.dart';
import 'session_state.dart';

class SessionCubit extends Cubit<SessionState> {
  SessionCubit({
    required this.repository,
    required this.tokenStore,
    required this.cache,
    required this.unauthorizedBus,
  }) : super(const SessionState(status: SessionStatus.unknown)) {
    _unauthorizedSub = unauthorizedBus.stream.listen((_) => logout());
  }

  final Repository repository;
  final SecureTokenStore tokenStore;
  final HiveCache? cache;
  final UnauthorizedBus unauthorizedBus;

  StreamSubscription<void>? _unauthorizedSub;

  Future<void> checkSession() async {
    try {
      final token = await tokenStore.readToken();
      if (token == null || token.isEmpty) {
        emit(const SessionState(status: SessionStatus.unauthenticated));
        return;
      }
      final cachedUser = cache?.readUser();
      emit(SessionState(
        status: SessionStatus.authenticated,
        user: cachedUser ??
            const User(
              id: 'restored',
              name: 'Customer',
              email: '',
              role: 'CUSTOMER',
            ),
      ));
    } on Object catch (_) {
      emit(const SessionState(status: SessionStatus.unauthenticated));
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    emit(const SessionState(status: SessionStatus.submitting));
    try {
      final session = await repository.login(email: email, password: password);
      await cache?.cacheUser(session.user);
      emit(SessionState(
        status: SessionStatus.authenticated,
        user: session.user,
      ));
    } on Failure catch (failure) {
      emit(SessionState(
        status: SessionStatus.unauthenticated,
        message: failure.message,
        offline: failure is NetworkFailure,
      ));
    }
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    emit(const SessionState(status: SessionStatus.submitting));
    try {
      final session = await repository.register(
        name: name,
        email: email,
        password: password,
      );
      await cache?.cacheUser(session.user);
      emit(SessionState(
        status: SessionStatus.authenticated,
        user: session.user,
      ));
    } on Failure catch (failure) {
      emit(SessionState(
        status: SessionStatus.unauthenticated,
        message: failure.message,
        offline: failure is NetworkFailure,
      ));
    }
  }

  Future<void> logout() async {
    await repository.logout();
    await cache?.clearAll();
    emit(const SessionState(status: SessionStatus.unauthenticated));
  }

  @override
  Future<void> close() async {
    await _unauthorizedSub?.cancel();
    return super.close();
  }
}
