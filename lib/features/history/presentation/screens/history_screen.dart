import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/widgets/zero_app_bar.dart';
import '../../../notes/domain/note_models.dart';
import '../../../notes/providers/notes_providers.dart';
import '../../../notes/presentation/widgets/memo_actions.dart';
import '../../../notes/presentation/widgets/notes_view.dart';
import '../widgets/calendar_grid.dart';
import '../widgets/day_detail_card.dart';
import '../../providers/history_provider.dart';

/// 記録タブ。上の切り替えで「カレンダー」と「メモ」を行き来する（選んだ側はタブを移っても保つ）。
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(historyViewProvider);
    final isNotes = view == HistoryView.notes;

    return Scaffold(
      appBar: ZeroAppBar(
        title: l10n.history_title,
        actions: [
          if (isNotes)
            IconButton(
              tooltip: l10n.memo_new_folder,
              icon: const Icon(Icons.create_new_folder_outlined),
              onPressed: () async {
                final name = await promptFolderName(context, ref);
                if (name == null) return;
                final r = await ref.read(notesRepositoryProvider).createFolder(name);
                // 作ったフォルダを開く（作ったばかりのメモが見えない、を避ける同じ考え方）。
                if (r.isOk) ref.read(noteFilterProvider.notifier).state = NoteFilter.folder(r.folder!.id);
              },
            ),
        ],
      ),
      floatingActionButton: isNotes
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/history/memo/new'),
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.memo_new),
              shape: const StadiumBorder(),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.sm),
            child: _ViewSwitch(view: view),
          ),
          Expanded(child: isNotes ? const NotesView() : const _CalendarView()),
        ],
      ),
    );
  }
}

/// ピル型の「カレンダー｜メモ」。
class _ViewSwitch extends ConsumerWidget {
  const _ViewSwitch({required this.view});

  final HistoryView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    Widget seg(HistoryView v, String label) {
      final selected = view == v;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          excludeSemantics: true,
          onTap: () => ref.read(historyViewProvider.notifier).state = v,
          child: Material(
            color: selected ? scheme.surface : Colors.transparent,
            shape: const StadiumBorder(),
            elevation: selected ? 1 : 0,
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => ref.read(historyViewProvider.notifier).state = v,
              child: SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: l10n.history_view_label,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(AppSpacing.radiusFull)),
        child: Row(
          children: [
            seg(HistoryView.calendar, l10n.history_view_calendar),
            seg(HistoryView.notes, l10n.history_view_notes),
          ],
        ),
      ),
    );
  }
}

/// カレンダー側（これまでの表示のまま）。
class _CalendarView extends ConsumerWidget {
  const _CalendarView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final historyState = ref.watch(historyProvider);
    final releaseCounts =
        ref.watch(historyReleaseCountsProvider).valueOrNull ?? const <DateTime, int>{};

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CalendarGrid(
            recordedDates: historyState.recordedDates,
            releasedDates: releaseCounts.keys.toSet(),
            selectedDate: historyState.selectedDate,
            onDateSelected: (date) {
              ref.read(historyProvider.notifier).selectDate(date);
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.history_legend,
            style: AppTypography.caption.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (historyState.selectedDate != null)
            DayDetailCard(
              date: historyState.selectedDate!,
              recordings: historyState.selectedDateRecordings,
              releaseCount: releaseCounts[historyState.selectedDate!] ?? 0,
            )
          else if (historyState.recordedDates.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xl),
              child: Center(
                child: Text(
                  l10n.history_empty,
                  style: AppTypography.body.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
