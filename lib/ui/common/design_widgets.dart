import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/models/booking.dart';
import '../../data/models/booking_status.dart';
import 'app_theme.dart';

extension BookingStatusStyle on BookingStatus {
  IconData get icon => switch (this) {
        BookingStatus.pending => Icons.schedule_rounded,
        BookingStatus.confirmed => Icons.verified_outlined,
        BookingStatus.inProgress => Icons.engineering_outlined,
        BookingStatus.completed => Icons.check_circle_outline_rounded,
        BookingStatus.cancelled => Icons.cancel_outlined,
      };

  Color foreground(Brightness brightness) {
    final light = brightness == Brightness.light;
    return switch (this) {
      BookingStatus.pending =>
        light ? const Color(0xFFB45309) : const Color(0xFFFBBF24),
      BookingStatus.confirmed =>
        light ? const Color(0xFF1D4ED8) : const Color(0xFF60A5FA),
      BookingStatus.inProgress =>
        light ? const Color(0xFF0F766E) : const Color(0xFF2DD4BF),
      BookingStatus.completed =>
        light ? const Color(0xFF15803D) : const Color(0xFF4ADE80),
      BookingStatus.cancelled =>
        light ? const Color(0xFFB91C1C) : const Color(0xFFF87171),
    };
  }

  Color background(Brightness brightness) => foreground(brightness).withValues(
        alpha: brightness == Brightness.light ? 0.12 : 0.18,
      );
}

class CategoryVisual {
  const CategoryVisual({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  static CategoryVisual of(String category) {
    return switch (category.toLowerCase()) {
      'cleaning' => const CategoryVisual(
          icon: Icons.cleaning_services_rounded,
          color: Color(0xFF0284C7),
        ),
      'repair' => const CategoryVisual(
          icon: Icons.build_rounded,
          color: Color(0xFFD97706),
        ),
      'beauty' => const CategoryVisual(
          icon: Icons.auto_awesome_rounded,
          color: Color(0xFFDB2777),
        ),
      'tech' => const CategoryVisual(
          icon: Icons.laptop_mac_rounded,
          color: Color(0xFF4F46E5),
        ),
      'delivery' => const CategoryVisual(
          icon: Icons.local_shipping_rounded,
          color: Color(0xFF059669),
        ),
      'tutoring' => const CategoryVisual(
          icon: Icons.school_rounded,
          color: Color(0xFF7C3AED),
        ),
      _ => const CategoryVisual(
          icon: Icons.miscellaneous_services_rounded,
          color: Color(0xFF2563EB),
        ),
    };
  }
}

class CategoryIconBox extends StatelessWidget {
  const CategoryIconBox({
    super.key,
    required this.category,
    this.size = 46,
  });

  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final visual = CategoryVisual.of(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: visual.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Icon(
        visual.icon,
        color: visual.color,
        size: size * 0.5,
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fg = status.foreground(brightness);
    final bg = status.background(brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 15, color: fg),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class MetaPill extends StatelessWidget {
  const MetaPill({
    super.key,
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = color ?? scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
  });

  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title!,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

class EmptyDetailPlaceholder extends StatelessWidget {
  const EmptyDetailPlaceholder({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: 0.55),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 32, color: scheme.primary),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FilterPillDropdown<T> extends StatelessWidget {
  const FilterPillDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.icon,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: Theme.of(context).dividerTheme.color ?? scheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: DropdownButtonHideUnderline(
                child: DropdownButton<T>(
                  value: value,
                  isDense: true,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  items: items,
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BookingTimelineView extends StatelessWidget {
  const BookingTimelineView({super.key, required this.timeline});

  final List<BookingStatusChange> timeline;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        for (var i = 0; i < timeline.length; i++) ...[
          _TimelineRow(
            change: timeline[i],
            isLast: i == timeline.length - 1,
            color: timeline[i].status.foreground(brightness),
            lineColor: scheme.outlineVariant,
          ),
        ],
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.change,
    required this.isLast,
    required this.color,
    required this.lineColor,
  });

  final BookingStatusChange change;
  final bool isLast;
  final Color color;
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(change.status.icon, size: 13, color: color),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: lineColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    change.status.label,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('EEE d MMM · HH:mm').format(change.changedAt),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  if (change.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      change.note,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
