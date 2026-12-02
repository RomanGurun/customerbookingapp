import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../data/models/booking.dart';
import '../../data/models/booking_status.dart';
import '../../data/native/notification_service.dart';
import '../../data/repository.dart';
import '../../domain/booking_rules.dart';
import '../../state/bookings/booking_detail_cubit.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../common/app_theme.dart';
import '../common/design_widgets.dart';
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
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return BlocProvider<BookingDetailCubit>(
      create: (context) => BookingDetailCubit(
        repository: context.read<Repository>(),
        bookingId: bookingId,
      ),
      child: BlocListener<ConnectivityCubit, bool>(
        listenWhen: (previous, current) => !previous && current,
        listener: (context, _) => context.read<BookingDetailCubit>().load(),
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
            final content = Column(
              children: [
                OfflineBanner(visible: offline),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    StatusBadge(status: booking.status),
                                    const Spacer(),
                                    Text(
                                      '#${booking.id}',
                                      style: textTheme.labelMedium?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  booking.serviceName,
                                  style: textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const Divider(height: AppSpacing.lg),
                                _InfoRow(
                                  icon: Icons.person_outline_rounded,
                                  label: 'Booked by',
                                  value: booking.customerName,
                                ),
                                _InfoRow(
                                  icon: Icons.calendar_today_outlined,
                                  label: 'When',
                                  value: DateFormat('EEE d MMM · HH:mm')
                                      .format(booking.slot.startTime),
                                ),
                                _InfoRow(
                                  icon: Icons.location_on_outlined,
                                  label: 'Address',
                                  value: booking.address,
                                ),
                                if (booking.notes.isNotEmpty)
                                  _InfoRow(
                                    icon: Icons.notes_rounded,
                                    label: 'Notes',
                                    value: booking.notes,
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SectionCard(
                          title: 'Status history',
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: BookingTimelineView(
                            timeline: booking.timeline,
                          ),
                        ),
                        if (BookingRules.canCancel(booking.status)) ...[
                          const SizedBox(height: AppSpacing.md),
                          FilledButton.tonalIcon(
                            onPressed: offline || state.cancelling
                                ? null
                                : () => _confirmCancel(context),
                            icon: state.cancelling
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : const Icon(Icons.cancel_outlined),
                            label: const Text('Cancel booking'),
                          ),
                        ],
                        if (repository.supportsMockStatus) ...[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest
                                  .withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: Border.all(
                                color: scheme.outlineVariant,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Live WebSocket demo (mock server)',
                                  style: textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Simulates server-pushed status updates and '
                                  'real OS notification banners automatically.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Wrap(
                                  spacing: AppSpacing.sm,
                                  runSpacing: AppSpacing.sm,
                                  children: [
                                    if (nextStatus != null)
                                      OutlinedButton.icon(
                                        onPressed: offline
                                            ? null
                                            : () {
                                                final target = nextStatus!;
                                                repository.emitMockStatus(
                                                  bookingId: booking.id,
                                                  status: target,
                                                );
                                                unawaited(
                                                  _notifyStatusChange(
                                                    context: context,
                                                    booking: booking,
                                                    status: target,
                                                  ),
                                                );
                                              },
                                        icon: const Icon(Icons.bolt_outlined),
                                        label: Text(
                                          'Simulate ${nextStatus.label.toLowerCase()} update',
                                        ),
                                      ),
                                    TextButton.icon(
                                      onPressed: offline
                                          ? null
                                          : () => _scheduleBackgroundPush(
                                                context: context,
                                                booking: booking,
                                              ),
                                      icon: const Icon(
                                        Icons.notifications_active_outlined,
                                      ),
                                      label: const Text(
                                        'Test background push (5s)',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
            return embedded
                ? content
                : RefreshIndicator(
                    onRefresh: () => context.read<BookingDetailCubit>().load(),
                    child: content,
                  );
          },
        ),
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

  NotificationService? _maybeNotifications(BuildContext context) {
    try {
      return context.read<NotificationService>();
    } on Object {
      // Isolated widget tests may render BookingDetailView without a provider.
      return null;
    }
  }

  Future<bool> _ensureAuthorizedOrPrompt(
    BuildContext context,
    NotificationService notifications,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final permission = await notifications.ensurePermission();
    if (permission == NotificationPermission.authorized) {
      return true;
    }

    messenger
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Notifications are off — enable them in Settings to get '
            'booking alerts.',
          ),
          action: SnackBarAction(
            label: 'Settings',
            onPressed: notifications.openSettings,
          ),
        ),
      );
    return false;
  }

  Future<void> _notifyStatusChange({
    required BuildContext context,
    required Booking booking,
    required BookingStatus status,
  }) async {
    final notifications = _maybeNotifications(context);
    if (notifications == null) return;
    final authorized = await _ensureAuthorizedOrPrompt(context, notifications);
    if (!authorized) return;

    final title = switch (status) {
      BookingStatus.confirmed => 'Booking confirmed',
      BookingStatus.inProgress => 'Booking in progress',
      BookingStatus.completed => 'Booking completed',
      BookingStatus.cancelled => 'Booking cancelled',
      BookingStatus.pending => 'Booking pending',
    };
    await notifications.showBookingNotification(
      bookingId: booking.id,
      title: title,
      body:
          'Your ${booking.serviceName} booking (#${booking.id}) is now ${status.label.toLowerCase()}.',
      type: 'status_changed',
    );
  }

  Future<void> _scheduleBackgroundPush({
    required BuildContext context,
    required Booking booking,
  }) async {
    final notifications = _maybeNotifications(context);
    if (notifications == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final authorized = await _ensureAuthorizedOrPrompt(context, notifications);
    if (!authorized) return;

    await notifications.showBookingNotification(
      bookingId: booking.id,
      title: 'Booking update (#${booking.id})',
      body: 'Tap to inspect ${booking.serviceName} booking details.',
      type: 'status_changed',
      delay: const Duration(seconds: 5),
    );
    if (!context.mounted) return;
    messenger
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Notification arrives in 5s — switch to Home and tap the banner to open #${booking.id}.',
          ),
        ),
      );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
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
