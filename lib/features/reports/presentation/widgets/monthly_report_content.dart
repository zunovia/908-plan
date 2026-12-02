import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/motion/motion.dart';
import '../../../../shared/widgets/zero_card.dart';
import '../../providers/report_provider.dart';
import 'highlight_card.dart';
import 'report_empty_card.dart';
import 'trend_line_chart.dart';

/// 月のレポートの中身。録音が 1 件も無い月は「まず 30 秒話してみましょう」の 1 枚だけ。
class MonthlyReportContent extends ConsumerWidget {
  const MonthlyReportContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final reportState = ref.watch(monthlyReportProvider);
    if (reportState.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!reportState.hasData) {
      return const Column(
        key: ValueKey('monthly-empty'),
        children: [ReportEmptyCard()],
      );
    }
    final cards = <Widget>[
      TrendLineChart(metrics: reportState.metrics),
      HighlightCard(highlight: reportState.highlight),
      if (reportState.inquiry != null)
        ZeroCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.report_monthly_comparison,
                style: AppTypography.heading.copyWith(color: scheme.onSurface, fontSize: 16),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                reportState.inquiry!,
                style: AppTypography.miniInsight.copyWith(color: scheme.onSurface),
              ),
            ],
          ),
        ),
      ZeroCard(
        child: Text(
          l10n.report_monthly_tone_natural,
          style: AppTypography.body.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    ];
    return Column(
      key: const ValueKey('monthly-content'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          reportState.dateRange,
          style: AppTypography.body.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.md),
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.lg),
          StaggerIn(index: i, child: cards[i]),
        ],
      ],
    );
  }
}
