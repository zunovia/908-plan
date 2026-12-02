import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/motion/motion.dart';
import '../../../../shared/widgets/zero_card.dart';
import '../widgets/daily_prompt_card.dart';
import '../widgets/duration_selector.dart';
import '../widgets/zero_score_section.dart';
import '../../providers/home_provider.dart';
import '../../data/daily_prompts.dart';

/// 時間帯のあいさつ（5〜10時・11〜16時・17〜21時・それ以外）。
String homeGreeting(AppLocalizations l10n, DateTime now) {
  final h = now.hour;
  if (h >= 5 && h < 11) return l10n.home_greeting_morning;
  if (h >= 11 && h < 17) return l10n.home_greeting_afternoon;
  if (h >= 17 && h < 22) return l10n.home_greeting_evening;
  return l10n.home_greeting_night;
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final homeState = ref.watch(homeProvider);
    final now = DateTime.now();
    final locale = Localizations.localeOf(context).toString();
    final dateText = DateFormat.MMMMEEEEd(locale).format(now);

    // 録音ボタンは画面の下に固定し、上の内容だけをスクロールさせる。
    // （以前はすべてをスクロールに入れていて、Pixel 6a などでは録音ボタンが
    // 画面の外にあり、下へスクロールしないと見えなかった。）
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header: date + greeting, streak pill
                      StaggerIn(
                        index: 0,
                        // 幅が足りない（大きい文字など）ときは、ピルをあいさつの下に送る。
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            Padding(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dateText,
                                    style: AppTypography.caption.copyWith(color: scheme.onSurfaceVariant),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    homeGreeting(l10n, now),
                                    style: AppTypography.display.copyWith(color: scheme.onSurface),
                                  ),
                                ],
                              ),
                            ),
                            _StreakPill(streak: homeState.streak),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md + 2),
                      // ZERO score card
                      StaggerIn(
                        index: 1,
                        child: ZeroCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.home_score_title,
                                style: AppTypography.caption.copyWith(color: scheme.onSurfaceVariant),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              const ZeroScoreSection(),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md + 2),
                      // Daily prompt
                      StaggerIn(
                        index: 2,
                        child: DailyPromptCard(prompt: getDailyPrompt(l10n, homeState.promptDayNumber)),
                      ),
                    ],
                  ),
                ),
              ),
              // Duration + record button (always visible). 横向き・小さい画面・大きい
              // 文字で収まらないときは、画面の 6 割までにしてその中でスクロールする
              // （はみ出しの例外を出さない）。
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.6),
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
                  child: StaggerIn(
                    index: 3,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DurationSelector(
                          selected: homeState.selectedDuration,
                          onChanged: (duration) {
                            ref.read(homeProvider.notifier).setDuration(duration);
                          },
                        ),
                        const SizedBox(height: AppSpacing.md + 4),
                        _RecordButton(
                          label: l10n.home_record_label,
                          onTap: () => context.push(
                            '/recording?duration=${homeState.selectedDuration.seconds}',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 連続日数のピル（0 日のときは「今日から始めよう」）。
class _StreakPill extends StatelessWidget {
  const _StreakPill({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final style = AppTypography.caption.copyWith(
      color: scheme.onPrimaryContainer,
      fontWeight: FontWeight.w500,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department_outlined, size: 16, color: scheme.onPrimaryContainer),
          const SizedBox(width: 6),
          // 大きい文字でピルが画面より広くなるときは、中で折り返す。
          Flexible(
            child: streak > 0
                ? CountUpText(
                    value: streak,
                    style: style,
                    format: (n) => l10n.home_streak_short(n),
                  )
                : Text(l10n.home_start_today, style: style),
          ),
        ],
      ),
    );
  }
}

/// 録音ボタン（80px・薄い輪つき）と下のラベル。
class _RecordButton extends StatelessWidget {
  const _RecordButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary,
                boxShadow: [
                  BoxShadow(color: scheme.primaryContainer, spreadRadius: 8),
                  BoxShadow(
                    color: scheme.primary.withValues(alpha: 0.35),
                    offset: const Offset(0, 12),
                    blurRadius: 28,
                  ),
                ],
              ),
              child: Icon(Icons.mic_none_rounded, color: scheme.onPrimary, size: 36),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          label,
          style: AppTypography.body.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
