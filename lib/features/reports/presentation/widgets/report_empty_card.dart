import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/widgets/zero_button.dart';
import '../../../../shared/widgets/zero_card.dart';

/// 録音がまだ無い期間の 1 枚だけのカード。「まず 30 秒話してみましょう」と録音への導線。
class ReportEmptyCard extends StatelessWidget {
  const ReportEmptyCard({super.key});

  /// 録音画面（30 秒）。ホームの録音ボタンと同じ行き先。
  static const String recordingPath = '/recording?duration=30';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ZeroCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.mic_none_rounded, color: scheme.onPrimaryContainer),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            l10n.report_empty_title,
            style: AppTypography.philosophy.copyWith(color: scheme.onSurface, fontSize: 20, height: 1.6),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.report_empty_body,
            style: AppTypography.body.copyWith(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.md),
          ZeroButton(
            icon: Icons.mic_none_rounded,
            label: l10n.home_record_label,
            onPressed: () => context.push(recordingPath),
          ),
        ],
      ),
    );
  }
}
