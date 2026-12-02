import 'package:flutter/material.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../shared/widgets/zero_card.dart';
import 'rel_styles.dart';

/// 空の状態のやさしいカード（記録がまだ無いときなど）。小さな印と一文だけ。
class RelEmptyCard extends StatelessWidget {
  const RelEmptyCard({super.key, required this.message, this.icon = Icons.spa_outlined});

  /// 一文（責めない言い方で）。
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = RelPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ZeroCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md + 2, vertical: AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 22, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(message, style: RelStyles.body.copyWith(color: p.subText, fontSize: 14))),
        ],
      ),
    );
  }
}
