import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/errors/failure.dart';
import '../../data/models/service_model.dart';
import '../../data/models/slot.dart';
import '../../data/repository.dart';

enum ServiceDetailStatus { loading, success, failure }

class ServiceDetailState extends Equatable {
  const ServiceDetailState({
    this.status = ServiceDetailStatus.loading,
    this.service,
    this.slots = const [],
    this.selectedDate,
    this.message = '',
    this.offline = false,
  });

  final ServiceDetailStatus status;
  final ServiceModel? service;
  final List<Slot> slots;
  final DateTime? selectedDate;
  final String message;
  final bool offline;

  List<Slot> get availableSlots =>
      slots.where((slot) => slot.available).toList(growable: false);

  @override
  List<Object?> get props =>
      [status, service, slots, selectedDate, message, offline];
}

class ServiceDetailCubit extends Cubit<ServiceDetailState> {
  ServiceDetailCubit({required this.repository, required this.serviceId})
      : super(const ServiceDetailState()) {
    load();
  }

  final Repository repository;
  final String serviceId;

  Future<void> load() async {
    emit(const ServiceDetailState(status: ServiceDetailStatus.loading));
    final date = DateTime.now();
    final ServiceModel service;
    try {
      service = await repository.getService(serviceId);
    } on Failure catch (failure) {
      emit(ServiceDetailState(
        status: ServiceDetailStatus.failure,
        message: failure.message,
        offline: failure is NetworkFailure,
      ));
      return;
    }

    try {
      final slots = await repository.getSlots(serviceId, date);
      emit(ServiceDetailState(
        status: ServiceDetailStatus.success,
        service: service,
        slots: slots,
        selectedDate: date,
      ));
    } on Failure catch (failure) {
      // The cached service is still useful offline; only the slot picker is
      // unavailable.
      emit(ServiceDetailState(
        status: ServiceDetailStatus.success,
        service: service,
        selectedDate: date,
        message: failure.message,
        offline: failure is NetworkFailure,
      ));
    }
  }

  Future<void> selectDate(DateTime date) async {
    emit(state.copyForDate(date));
    try {
      final slots = await repository.getSlots(serviceId, date);
      emit(state.copyWithSlots(slots));
    } on Failure catch (failure) {
      emit(state.copyWithError(failure.message, failure is NetworkFailure));
    }
  }
}

extension on ServiceDetailState {
  ServiceDetailState copyForDate(DateTime date) => ServiceDetailState(
        status: status,
        service: service,
        slots: slots,
        selectedDate: date,
        message: message,
        offline: offline,
      );

  ServiceDetailState copyWithSlots(List<Slot> slots) => ServiceDetailState(
        status: ServiceDetailStatus.success,
        service: service,
        slots: slots,
        selectedDate: selectedDate,
        message: '',
        offline: false,
      );

  ServiceDetailState copyWithError(String message, bool offline) =>
      ServiceDetailState(
        status: ServiceDetailStatus.success,
        service: service,
        slots: slots,
        selectedDate: selectedDate,
        message: message,
        offline: offline,
      );
}
