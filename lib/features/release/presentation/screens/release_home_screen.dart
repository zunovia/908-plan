import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/motion/motion.dart';
import '../../../../shared/widgets/zero_card.dart';
import '../../data/release_repository.dart';
import '../../domain/records.dart';
import '../../providers/release_providers.dart';
import '../release_ui.dart';
import '../widgets/crisis_banner.dart';
import '../widgets/rel_empty_card.dart';
import '../widgets/rel_styles.dart';
import '../widgets/record_card.dart';
import '../widgets/today_card.dart';
import '../widgets/week_dots.dart';

/// 「手放す」タブ（承認済みデザイン Release）。上から: 題＋今月の回数＋7 日点灯、
/// 15 秒のひと言、入口 4 つ（いまの気持ちから／書いて手放す／気持ちから話す／呼吸）、
/// 今日の一枚、あとで手放す、よく手放した記憶、最近の記録。広告なし。
class ReleaseHomeScreen extends ConsumerStatefulWidget {
  const ReleaseHomeScreen({super.key});

  @override
  ConsumerState<ReleaseHomeScreen> createState() => _ReleaseHomeScreenState();
}

class _ReleaseHomeScreenState extends ConsumerState<ReleaseHomeScreen> {
  /// 「あとで手放す」の処理中（連打で二重に足さない）。
  bool _addingLater = false;

  /// 「あとで手放す」: いまの時刻を待ち行列に入れる（後で書く画面から手放せる）。
  /// 追加したら「取り消す」付きで知らせる。取り消しは今回新しく足したときだけ消す。
  Future<void> _addLater() async {
    if (_addingLater) return;
    setState(() => _addingLater = true);
    try {
      final l10n = AppLocalizations.of(context);
      final messenger = ScaffoldMessenger.of(context);
      final repo = ref.read(releaseRepositoryProvider);
      final added = await repo.addPendingEvent(repo.nowMillis());
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(l10n.rel_vx_later_added),
          action: added.created
              ? SnackBarAction(
                  label: l10n.rel_vx_later_undo,
                  onPressed: () {
                    repo.deletePendingEvent(added.id);
                  },
                )
              : null,
        ));
    } finally {
      if (mounted) setState(() => _addingLater = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = RelPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final summary = ref.watch(releaseSummaryProvider).valueOrNull ?? ReleaseSummary.empty;
    final pending = ref.watch(releasePendingProvider).valueOrNull ?? const <PendingEvent>[];
    final today = ref.watch(releaseTodayCardProvider).valueOrNull;
    final crisisBanner = ref.watch(releaseCrisisBannerProvider);
    final frequent = ref.watch(releaseFrequentTagsProvider).valueOrNull ?? const [];
    final records = ref.watch(releaseRecordsProvider).valueOrNull ?? const <ReleaseSession>[];
    final caption = RelStyles.caption.copyWith(color: p.subText);
    final sectionTitle = RelStyles.caption.copyWith(color: p.subText, fontSize: 11, letterSpacing: 1);
    var stagger = 0;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg - 4, AppSpacing.md, AppSpacing.lg - 4, AppSpacing.lg),
          children: [
            StaggerIn(
              index: stagger++,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(l10n.rel_vx_tab_label, style: AppTypography.display.copyWith(color: p.text)),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      CountUpText(
                        value: summary.monthCount,
                        format: l10n.rel_home_month_count,
                        style: caption.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      WeekDots(days: summary.last7, semanticLabel: l10n.rel_home_last7_description),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (crisisBanner) ...[
              CrisisBanner(
                text: l10n.rel_home_crisis_banner_text,
                actionLabel: l10n.rel_home_crisis_banner_action,
                onTap: () => context.push(ReleasePaths.crisis),
              ),
              const SizedBox(height: 14),
            ],
            StaggerIn(
              index: stagger++,
              child: _QuickCard(
                eyebrow: l10n.rel_vx_quick_eyebrow,
                prompt: l10n.rel_vx_quick_prompt,
                actionLabel: l10n.rel_vx_quick_go,
                onTap: () => context.push(ReleasePaths.quick),
              ),
            ),
            const SizedBox(height: 14),
            if (!summary.hasAny) ...[
              Text(l10n.rel_home_first_time_hint, style: RelStyles.body.copyWith(color: p.subText, fontSize: 14)),
              const SizedBox(height: 14),
            ],
            StaggerIn(
              index: stagger++,
              child: Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _EntryTile(
                            icon: Icons.donut_large_outlined,
                            color: AppColors.emotion('anxious', dark: dark, fallback: scheme.primary),
                            title: l10n.rel_vx_tile_feelings,
                            sub: l10n.rel_vx_tile_feelings_sub,
                            onTap: () => context.push(ReleasePaths.feelings),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _EntryTile(
                            icon: Icons.edit_outlined,
                            color: scheme.primary,
                            title: l10n.rel_vx_tile_write,
                            sub: l10n.rel_vx_tile_write_sub,
                            onTap: () => context.push(ReleasePaths.write),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _EntryTile(
                            icon: Icons.chat_bubble_outline,
                            color: AppColors.chartExpression(dark),
                            title: l10n.rel_vx_tile_talk,
                            sub: l10n.rel_vx_tile_talk_sub,
                            onTap: () => context.push(ReleasePaths.chat),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _EntryTile(
                            icon: Icons.air,
                            color: AppColors.chartClarity(dark),
                            title: l10n.rel_breath_title,
                            sub:
                                '${l10n.rel_breath_duration_1min}・${l10n.rel_breath_duration_3min}・${l10n.rel_breath_duration_5min}',
                            onTap: () => context.push(ReleasePaths.breath),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (today != null && today.word.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              StaggerIn(
                index: stagger++,
                child: TodayCard(
                  eyebrow: l10n.rel_home_today_card,
                  word: today.word,
                  line: today.line,
                  tapHint: l10n.rel_home_today_tap,
                  onTap: () => context.push(ReleasePaths.quick),
                ),
              ),
            ],
            if (summary.welcomeBack)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Text(l10n.rel_home_welcome_back, textAlign: TextAlign.center, style: caption),
              ),
            const SizedBox(height: 14),
            StaggerIn(
              index: stagger++,
              child: _LaterCard(
                pending: pending,
                adding: _addingLater,
                onAdd: _addLater,
              ),
            ),
            if (frequent.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.rel_review_often_title, style: sectionTitle),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: 6,
                children: [
                  for (final f in frequent) RelTagPill(label: '${relTagLabel(l10n, f.tag)} ${f.count}'),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(child: Text(l10n.rel_records_title, style: sectionTitle)),
                TextButton(
                  onPressed: () => context.push(ReleasePaths.records),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: Text(l10n.rel_review_records_all),
                ),
              ],
            ),
            if (records.isEmpty)
              RelEmptyCard(message: l10n.rel_records_empty)
            else
              for (final r in records.take(3)) ...[
                RecordCard(
                  record: r,
                  onReleaseAgain: () => context.push(ReleasePaths.writeWith(source: r.id)),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

/// 最上段の「15 秒のひと言」。主色のグラデーション、白い丸いボタンで短い手放しへ。
class _QuickCard extends StatelessWidget {
  const _QuickCard({required this.eyebrow, required this.prompt, required this.actionLabel, required this.onTap});

  final String eyebrow;
  final String prompt;
  final String actionLabel;
  final VoidCallback onTap;

  /// グラデーションの終わりの色（文字との 4.5:1 を保つため、主色を onPrimary 側へ少しだけ寄せる）。
  static Color gradientEnd(ColorScheme s) => Color.lerp(s.primary, s.onPrimary, 0.14)!;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, gradientEnd(scheme)],
        ),
        boxShadow: [
          BoxShadow(offset: const Offset(0, 12), blurRadius: 28, color: scheme.primary.withValues(alpha: 0.30)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: AppTypography.caption.copyWith(
              color: scheme.onPrimary,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            prompt,
            style: AppTypography.philosophy.copyWith(color: scheme.onPrimary, fontSize: 20, height: 1.6),
          ),
          const SizedBox(height: 12),
          Semantics(
            button: true,
            label: actionLabel,
            excludeSemantics: true,
            child: Material(
              color: scheme.onPrimary,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          actionLabel,
                          style: AppTypography.body.copyWith(color: scheme.secondary, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 入口タイル（色つきの印・題・ひとこと）。
class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.sub,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String sub;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return Semantics(
      button: true,
      label: '$title. $sub',
      excludeSemantics: true,
      // 影は外側の箱に付ける。Ink に付けると Material の四角い範囲で切られ、
      // 角に四角い影が残り、中央も影で灰色にくすむ。
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppSpacing.cardShadows(scheme.brightness),
        ),
        child: Material(
          color: scheme.surfaceContainerLow,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: dark ? BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)) : BorderSide.none,
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: dark ? 0.22 : 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 22, color: color),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: AppTypography.body.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10 - 6),
                  Text(sub, style: AppTypography.caption.copyWith(color: scheme.onSurfaceVariant, fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 「あとで手放す」。見出し＋追加ボタン、未処理があれば並べる。
class _LaterCard extends ConsumerWidget {
  const _LaterCard({required this.pending, required this.adding, required this.onAdd});

  final List<PendingEvent> pending;
  final bool adding;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = RelPalette.of(context);
    return ZeroCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pending.isEmpty ? l10n.rel_review_later_title : l10n.rel_home_pending_count(pending.length),
                  style: RelStyles.body.copyWith(color: p.text, fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton.icon(
                onPressed: adding ? null : onAdd,
                icon: const Icon(Icons.schedule, size: 18),
                label: Text(l10n.rel_vx_later_add),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              ),
            ],
          ),
          for (final e in pending.take(5))
            Container(
              padding: const EdgeInsets.symmetric(vertical: 2),
              decoration:
                  BoxDecoration(border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant))),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.rel_review_later_item(relTimeLabel(e.occurredAt, l10n.localeName)),
                      style: RelStyles.body.copyWith(color: p.text, fontSize: 14),
                    ),
                  ),
                  TextButton(
                    onPressed: () => ref.read(releaseRepositoryProvider).deletePendingEvent(e.id),
                    style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    child: Text(l10n.rel_review_later_dismiss),
                  ),
                  OutlinedButton(
                    onPressed: () => context.push(ReleasePaths.writeWith(pending: e.id)),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(48, 40)),
                    child: Text(l10n.rel_review_later_now),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
