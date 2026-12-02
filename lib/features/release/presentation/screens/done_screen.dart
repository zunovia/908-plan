import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/motion/motion.dart';
import '../../data/release_repository.dart';
import '../../domain/content_models.dart';
import '../../domain/quote_pick.dart';
import '../../domain/weekly_letter.dart';
import '../../providers/release_providers.dart';
import '../release_ui.dart';
import '../widgets/mood_picker.dart';
import '../widgets/rel_styles.dart';

/// 完了画面（Luckarise の Done）。「手放しました。」・委ねる一文・今月 N 回目（節目は一言添える）・任意の気分・導線 3 つ。
/// 広告・アプリ内レビュー依頼はなし。
class DoneScreen extends ConsumerStatefulWidget {
  const DoneScreen({super.key, required this.sessionId});

  /// 完了したセッション。
  final String sessionId;

  @override
  ConsumerState<DoneScreen> createState() => _DoneScreenState();
}

class _DoneScreenState extends ConsumerState<DoneScreen> {
  late final ReleaseRepository _repo;
  String? _surrender;
  QuoteItem? _quote;
  int _monthCount = 0;
  bool _milestone = false;
  int? _moodAfter;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(releaseRepositoryProvider);
    _load();
  }

  Future<void> _load() async {
    final session = _repo.sessionById(widget.sessionId);
    final summary = _repo.summary();
    String? line;
    try {
      final lang = ref.read(releaseContentLangProvider);
      final file = await ref.read(contentRepositoryProvider).surrender(lang);
      final items = file?.items ?? const [];
      final night = _repo.isNight();
      final pool = items.where((i) => i.night == night).toList();
      final use = pool.isEmpty ? items : pool;
      if (use.isNotEmpty) line = use[Random().nextInt(use.length)].text;
    } catch (_) {
      // 一文が無くても完了の表示はできる。
    }
    // 短い言葉（quotes.json。言語に無ければ en）。読み込めなければ出さない。
    QuoteItem? quote;
    try {
      final lang = ref.read(releaseContentLangProvider);
      final items = await ref.read(contentRepositoryProvider).quotes(lang);
      quote = QuotePicker.pick(
        items,
        seed: widget.sessionId,
        recentIds: ref.read(releaseSettingsProvider).recentQuoteIds,
      );
      if (quote != null) {
        await ref.read(releaseSettingsProvider.notifier).pushRecentQuoteId(quote.id);
      }
    } catch (_) {
      quote = null;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _quote = quote;
      _surrender = line;
      _monthCount = summary.monthCount;
      _milestone = WeeklyLetter.isMilestone(summary.monthCount);
      _moodAfter = session?.moodAfter;
    });
  }

  void _setMood(int level) {
    final next = _moodAfter == level ? null : level;
    setState(() => _moodAfter = next);
    _repo.setMoodAfter(widget.sessionId, next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = RelPalette.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(ReleasePaths.home);
      },
      child: Scaffold(
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.go(ReleasePaths.write),
                        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                        child: Text(l10n.rel_done_one_more),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm + 4),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.go(ReleasePaths.home),
                        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                        child: Text(l10n.rel_done_close),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () => context.go('/reports'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: Text(l10n.rel_done_see_review),
                ),
              ],
            ),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: SoftBloom(
                      color: p.accent,
                      size: 160,
                      child: Icon(Icons.check_rounded, size: 40, color: p.accent),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.rel_done_released,
                    textAlign: TextAlign.center,
                    style: RelStyles.heading.copyWith(color: p.text, fontSize: 22),
                  ),
                  if (_surrender != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(_surrender!, textAlign: TextAlign.center, style: RelStyles.philosophy.copyWith(color: p.text)),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  if (!_loading)
                    Text(
                      _milestone ? l10n.rel_done_milestone(_monthCount) : l10n.rel_done_nth(_monthCount),
                      textAlign: TextAlign.center,
                      style: RelStyles.body.copyWith(color: p.iceText, fontSize: 16),
                    ),
                  if (_quote != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _quote!.text,
                      key: const ValueKey('done-quote'),
                      textAlign: TextAlign.center,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.miniInsight.copyWith(color: p.subText, fontSize: 14, height: 1.7),
                    ),
                    if (_quote!.source.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          _quote!.source,
                          key: const ValueKey('done-quote-source'),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: RelStyles.caption.copyWith(color: p.subText, fontSize: 11),
                        ),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  Text(l10n.rel_done_mood_optional, style: RelStyles.caption.copyWith(color: p.subText)),
                  const SizedBox(height: AppSpacing.xs),
                  MoodPicker(
                    selected: _moodAfter,
                    onSelect: _setMood,
                    semanticLabelFor: l10n.rel_mood_content_description,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
