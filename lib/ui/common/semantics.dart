import 'package:flutter/material.dart';

/// Icon button with a semantic label and a 48dp touch target.
class SemanticIconButton extends StatelessWidget {
  const SemanticIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip ?? label,
        onPressed: onPressed,
        padding: const EdgeInsets.all(12),
      ),
    );
  }
}
