import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/motion/motion.dart';
import '../../providers/report_provider.dart';
import 'agreement_card.dart';
import 'highlight_card.dart';
import 'inquiry_card.dart';
import 'normalization_card.dart';
import 'release_letter_card.dart';
import 'report_empty_card.dart';
import 'trend_line_chart.dart';
import 'weekly_voice_card.dart';

/// 週のレポートの中身。録音が 1 件も無い週は、全カードを並べず「まず 30 秒話してみましょう」の 1 枚だけ。
class WeeklyReportContent extends ConsumerWidget {
  const WeeklyReportContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportState = ref.watch(reportProvider);
    final scheme = Theme.of(context).colorScheme;
    if (reportState.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (!reportState.hasData) {
      return const Column(
        key: ValueKey('weekly-empty'),
        children: [ReportEmptyCard()],
      );
    }
    final cards = <Widget>[
      TrendLineChart(metrics: reportState.metrics),
      HighlightCard(highlight: reportState.highlight),
      const WeeklyVoiceCard(),
      const ReleaseLetterCard(),
      AgreementCard(result: reportState.agreement),
      InquiryCard(inquiry: reportState.inquiry),
      const NormalizationCard(),
    ];
    return Column(
      key: const ValueKey('weekly-content'),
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
