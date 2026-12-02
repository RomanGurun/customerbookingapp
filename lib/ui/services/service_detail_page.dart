import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../data/models/slot.dart';
import '../../data/repository.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../../state/services/service_detail_cubit.dart';
import '../common/state_widgets.dart';

class ServiceDetailPage extends StatelessWidget {
  const ServiceDetailPage({super.key, required this.serviceId});

  final String serviceId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Service details')),
      body: ServiceDetailView(serviceId: serviceId),
    );
  }
}

class ServiceDetailView extends StatelessWidget {
  const ServiceDetailView({
    super.key,
    required this.serviceId,
    this.embedded = false,
  });

  final String serviceId;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<ServiceDetailCubit>(
      create: (context) => ServiceDetailCubit(
        repository: context.read<Repository>(),
        serviceId: serviceId,
      ),
      child: BlocBuilder<ServiceDetailCubit, ServiceDetailState>(
        builder: (context, state) {
          if (state.status == ServiceDetailStatus.loading) {
            return const LoadingView(label: 'Loading service…');
          }
          if (state.status == ServiceDetailStatus.failure) {
            return ErrorView(
              message: state.message,
              onRetry: () => context.read<ServiceDetailCubit>().load(),
            );
          }
          final service = state.service!;
          final offline = context.watch<ConnectivityCubit>().state == false;
          final content = Column(
            children: [
              OfflineBanner(visible: offline),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(service.name,
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(
                        '${service.category} · ${service.durationMinutes} min · '
                        '£${service.price.toStringAsFixed(0)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      Text(service.description),
                      if (state.message.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          state.message,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (!service.active)
                        Chip(
                          avatar: const Icon(Icons.info_outline),
                          label: const Text('Currently unavailable'),
                          backgroundColor:
                              Theme.of(context).colorScheme.errorContainer,
                        ),
                      const SizedBox(height: 24),
                      Text('Provider',
                          style: Theme.of(context).textTheme.titleMedium),
                      Text(service.providerName),
                      const SizedBox(height: 24),
                      Text(
                        'Pick a date',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var index = 0; index < 3; index++) ...[
                              if (index > 0) const SizedBox(width: 8),
                              Builder(
                                builder: (context) {
                                  final date =
                                      DateTime.now().add(Duration(days: index));
                                  final selected = state.selectedDate != null &&
                                      _sameDay(state.selectedDate!, date);
                                  return ChoiceChip(
                                    label: Text(
                                      DateFormat('EEE d MMM').format(date),
                                    ),
                                    selected: selected,
                                    onSelected: offline
                                        ? null
                                        : (_) => context
                                            .read<ServiceDetailCubit>()
                                            .selectDate(date),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Available slots',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (state.availableSlots.isEmpty)
                        Text(
                          offline
                              ? 'Reconnect to check live availability.'
                              : 'No slots on this date. Try another day.',
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: state.availableSlots
                              .map((slot) => ActionChip(
                                    label: Text(DateFormat('HH:mm')
                                        .format(slot.startTime)),
                                    onPressed: offline || !service.active
                                        ? null
                                        : () => Navigator.of(context).pushNamed(
                                              '/bookings/create',
                                              arguments: {
                                                'serviceId': service.id,
                                                'slotId': slot.id,
                                                'date': slot.startTime
                                                    .toIso8601String(),
                                              },
                                            ),
                                  ))
                              .toList(),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
          return embedded
              ? content
              : RefreshIndicator(
                  onRefresh: () => context.read<ServiceDetailCubit>().load(),
                  child: content,
                );
        },
      ),
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

extension SlotTimeX on List<Slot> {
  List<Slot> get morning =>
      where((slot) => slot.startTime.hour < 12).toList(growable: false);
}
