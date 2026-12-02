import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';

import '../../../../core/constants/app_typography.dart';
import '../../../../shared/widgets/zero_card.dart';

/// 今日の問い（カード。小さな見出し＋明朝の問いかけ）。
class DailyPromptCard extends StatelessWidget {
  final String prompt;

  const DailyPromptCard({super.key, required this.prompt});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ZeroCard(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.home_prompt_eyebrow,
            style: AppTypography.caption.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.home_daily_prompt_quote(prompt),
            style: AppTypography.philosophy.copyWith(
              color: scheme.onSurface,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}
