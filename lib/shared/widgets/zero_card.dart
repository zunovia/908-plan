import 'package:flutter/material.dart';

import '../../core/constants/app_spacing.dart';

/// Voxna のカード（角丸 22・カード面の色・ごく薄い影）。
class ZeroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const ZeroCard({
    super.key,
    required this.child,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: isDark ? Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)) : null,
        boxShadow: AppSpacing.cardShadows(theme.brightness),
      ),
      child: child,
    );
  }
}
