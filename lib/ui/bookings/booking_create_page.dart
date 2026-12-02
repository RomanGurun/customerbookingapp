import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../core/errors/failure.dart';
import '../../core/format/currency.dart';
import '../../data/native/notification_service.dart';
import '../../data/repository.dart';
import '../../state/connectivity/connectivity_cubit.dart';
import '../common/app_theme.dart';
import '../common/design_widgets.dart';
import '../common/state_widgets.dart';

class BookingCreatePage extends StatefulWidget {
  const BookingCreatePage({super.key, required this.args});

  final Map<String, dynamic> args;

  @override
  State<BookingCreatePage> createState() => _BookingCreatePageState();
}

class _BookingCreatePageState extends State<BookingCreatePage> {
  final _address = TextEditingController(text: 'Lazimpat, Ward 2, Kathmandu');
  final _notes = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final address = _address.text.trim();
    if (address.isEmpty) {
      setState(() => _error = 'Please enter a service address.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    final repository = context.read<Repository>();
    final notifications = context.read<NotificationService>();
    try {
      final booking = await repository.createBooking(
        serviceId: widget.args['serviceId'] as String,
        slotId: widget.args['slotId'] as String,
        date: DateTime.parse(widget.args['date'] as String),
        notes: _notes.text.trim(),
        address: address,
      );
      if (!mounted) return;

      // First successful booking is a sensible moment to ask for notifications.
      final permission = await _askForNotifications(notifications);
      if (!mounted) return;
      if (permission == NotificationPermission.authorized) {
        final serviceName = widget.args['serviceName'] as String? ?? 'service';
        unawaited(
          notifications.showBookingNotification(
            bookingId: booking.id,
            title: 'Booking submitted',
            body:
                'Your $serviceName booking (#${booking.id}) is awaiting confirmation.',
            type: 'booking_submitted',
            delay: const Duration(seconds: 1),
          ),
        );
      }
      final nav = Navigator.of(context);
      nav.pushNamedAndRemoveUntil('/home', (_) => false, arguments: 2);
      nav.pushNamed('/bookings/${booking.id}');
    } on Failure catch (failure) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = failure.message;
      });
    }
  }

  Future<NotificationPermission> _askForNotifications(
      NotificationService notifications) async {
    final permission = await notifications.requestPermission();
    if (!mounted || permission != NotificationPermission.denied) {
      return permission;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'Booking submitted. Notifications are off — enable them in Settings '
          'to get live status updates.',
        ),
        action: SnackBarAction(
          label: 'Settings',
          onPressed: notifications.openSettings,
        ),
      ),
    );
    return permission;
  }

  @override
  Widget build(BuildContext context) {
    final date = DateTime.parse(widget.args['date'] as String);
    final offline = context.watch<ConnectivityCubit>().state == false;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final serviceName =
        widget.args['serviceName'] as String? ?? 'Selected service';
    final category = widget.args['category'] as String? ?? 'General';
    final providerName = widget.args['providerName'] as String?;
    final price = widget.args['price'] as num?;
    final duration = widget.args['durationMinutes'] as int?;

    return Scaffold(
      appBar: AppBar(title: const Text('Confirm booking')),
      body: SafeArea(
        child: Column(
          children: [
            OfflineBanner(visible: offline),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SectionCard(
                          title: 'Booking summary',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CategoryIconBox(category: category),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Service',
                                          style:
                                              textTheme.labelMedium?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                        Text(
                                          serviceName,
                                          style:
                                              textTheme.titleMedium?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        if (providerName != null &&
                                            providerName.isNotEmpty)
                                          Text(
                                            providerName,
                                            style:
                                                textTheme.bodySmall?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (price != null)
                                    Text(
                                      AppCurrency.formatNpr(price),
                                      style: textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: scheme.primary,
                                      ),
                                    ),
                                ],
                              ),
                              const Divider(height: AppSpacing.xl),
                              Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 18,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'When',
                                          style:
                                              textTheme.labelMedium?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                        Text(
                                          DateFormat('EEEE d MMMM · HH:mm')
                                              .format(date),
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (duration != null)
                                    MetaPill(
                                      icon: Icons.schedule_rounded,
                                      label: '$duration min',
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        SectionCard(
                          title: 'Service address',
                          child: TextField(
                            controller: _address,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Service address',
                              hintText: 'e.g. Lazimpat, Ward 2, Kathmandu',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        SectionCard(
                          title: 'Notes for provider',
                          child: TextField(
                            controller: _notes,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              labelText: 'Notes for the provider',
                              hintText:
                                  'Entry instructions, parking, or notes…',
                              alignLabelWithHint: true,
                            ),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: scheme.errorContainer,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline_rounded,
                                  color: scheme.onErrorContainer,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    _error!,
                                    style: TextStyle(
                                      color: scheme.onErrorContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xl),
                        FilledButton(
                          onPressed: _submitting || offline ? null : _confirm,
                          child: _submitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Confirm booking'),
                        ),
                        if (offline) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Reconnect to confirm this booking.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
