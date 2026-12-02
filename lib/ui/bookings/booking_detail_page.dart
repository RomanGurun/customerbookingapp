import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../data/models/booking.dart';
import '../../data/models/booking_status.dart';
import '../../data/repository.dart';
import '../../domain/booking_rules.dart';
import '../../state/bookings/booking_detail_cubit.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../common/state_widgets.dart';

class BookingDetailPage extends StatelessWidget {
  const BookingDetailPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Booking details')),
      body: BookingDetailView(bookingId: bookingId),
    );
  }
}

class BookingDetailView extends StatelessWidget {
  const BookingDetailView({
    super.key,
    required this.bookingId,
    this.embedded = false,
  });

  final String bookingId;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<BookingDetailCubit>(
      create: (context) => BookingDetailCubit(
        repository: context.read<Repository>(),
        bookingId: bookingId,
      ),
      child: BlocConsumer<BookingDetailCubit, BookingDetailState>(
        listener: (context, state) {
          if (state.message.isNotEmpty &&
              state.booking != null &&
              !state.cancelling) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.message)),
            );
          }
        },
        builder: (context, state) {
          if (state.status == BookingDetailStatus.loading) {
            return const LoadingView(label: 'Loading booking…');
          }
          if (state.status == BookingDetailStatus.failure ||
              state.booking == null) {
            return ErrorView(
              message: state.message,
              onRetry: () => context.read<BookingDetailCubit>().load(),
            );
          }
          final booking = state.booking!;
          final offline = context.watch<ConnectivityCubit>().state == false;
          final repository = context.read<Repository>();
          BookingStatus? nextStatus;
          for (final status in booking.status.allowedNext) {
            if (status != BookingStatus.cancelled) {
              nextStatus = status;
              break;
            }
          }
          final content = SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Chip(label: Text(booking.status.label)),
                    const Spacer(),
                    Text(
                      '#${booking.id}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(booking.serviceName,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 12),
                _InfoRow(label: 'Customer', value: booking.customerName),
                _InfoRow(
                  label: 'When',
                  value: DateFormat('EEE d MMM · HH:mm').format(
                    booking.slot.startTime,
                  ),
                ),
                _InfoRow(label: 'Address', value: booking.address),
                if (booking.notes.isNotEmpty)
                  _InfoRow(label: 'Notes', value: booking.notes),
                const SizedBox(height: 24),
                Text('Status history',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Column(
                  children: booking.timeline.map((change) {
                    return ListTile(
                      leading: const Icon(Icons.circle, size: 10),
                      title: Text(change.status.label),
                      subtitle: Text(
                        DateFormat('d MMM · HH:mm').format(change.changedAt),
                      ),
                    );
                  }).toList(),
                ),
                if (BookingRules.canCancel(booking.status)) ...[
                  const SizedBox(height: 16),
                  FilledButton.tonal(
                    onPressed: offline || state.cancelling
                        ? null
                        : () => _confirmCancel(context),
                    child: state.cancelling
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Cancel booking'),
                  ),
                ],
                if (repository.supportsMockStatus && nextStatus != null) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => repository.emitMockStatus(
                      bookingId: booking.id,
                      status: nextStatus!,
                    ),
                    icon: const Icon(Icons.bolt_outlined),
                    label: Text(
                      'Simulate ${nextStatus.label.toLowerCase()} update',
                    ),
                  ),
                  Text(
                    'Mock WebSocket event for the demo.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          );
          return embedded
              ? content
              : RefreshIndicator(
                  onRefresh: () => context.read<BookingDetailCubit>().load(),
                  child: content,
                );
        },
      ),
    );
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<BookingDetailCubit>().cancel();
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(label, style: Theme.of(context).textTheme.labelLarge),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

extension BookingUiX on Booking {
  String get statusLabel => status.label;
}
