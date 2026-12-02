import 'package:flutter/material.dart';

/// Centralized brand constants and visual emblem for ServeEasy.
abstract final class AppBrand {
  static const name = 'ServeEasy';
  static const tagline = 'Home Services & Booking';
  static const systemTitle = 'Service Booking & Order Management';
}

class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.compact = false,
    this.showTagline = true,
  });

  final bool compact;
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final iconSize = compact ? 38.0 : 52.0;

    final badge = Container(
      width: iconSize,
      height: iconSize,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, scheme.tertiary, 0.45) ?? scheme.primary,
          ],
        ),
        borderRadius: BorderRadius.circular(compact ? 11 : 16),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.24),
            blurRadius: compact ? 8 : 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(
        Icons.home_repair_service_rounded,
        color: scheme.onPrimary,
        size: compact ? 20 : 28,
      ),
    );

    if (compact) return badge;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        const SizedBox(width: 14),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppBrand.name,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              if (showTagline)
                Text(
                  AppBrand.tagline,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
