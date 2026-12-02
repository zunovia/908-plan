// 記録タブの「メモ」側: フォルダの絞り込みチップ・メモ一覧・空の状態。

import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/widgets/zero_card.dart';
import '../../../release/presentation/release_ui.dart';
import '../../domain/note_logic.dart';
import '../../domain/note_models.dart';
import '../../providers/notes_providers.dart';
import 'memo_actions.dart';

/// メモ側の画面本体。
class NotesView extends ConsumerWidget {
  const NotesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(notesDataProvider);
    // 読み込み中（AsyncLoading）と空（メモ 0 件）を区別する。
    final value = data.valueOrNull;
    if (value == null) {
      if (data.hasError) return const SizedBox.shrink();
      return const Center(child: CircularProgressIndicator());
    }
    final filter = NoteLogic.validFilter(ref.watch(noteFilterProvider), value.folders);
    final memos = NoteLogic.filtered(value.memos, value.folders, filter);
    final counts = NoteLogic.counts(value.memos, value.folders);
    final selectedFolder = filter.kind == NoteFilterKind.folder
        ? value.folders.firstWhere((f) => f.id == filter.folderId)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FilterChips(folders: value.folders, counts: counts, filter: filter),
        if (selectedFolder != null) _FolderHeader(folder: selectedFolder, count: counts.byFolder[selectedFolder.id] ?? 0),
        Expanded(
          child: memos.isEmpty
              ? _EmptyState(inFolder: value.memos.isNotEmpty || filter.kind != NoteFilterKind.all)
              : ListView.separated(
                  // 右下の「メモを書く」に隠れないよう下に余白。
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 96),
                  itemCount: memos.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => MemoCard(memo: memos[i]),
                ),
        ),
      ],
    );
  }
}

class _FilterChips extends ConsumerWidget {
  const _FilterChips({required this.folders, required this.counts, required this.filter});

  final List<NoteFolder> folders;
  final NoteCounts counts;
  final NoteFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void select(NoteFilter f) => ref.read(noteFilterProvider.notifier).state = f;
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
        children: [
          _Chip(
            label: l10n.memo_filter_all,
            count: counts.all,
            selected: filter == NoteFilter.all,
            onTap: () => select(NoteFilter.all),
          ),
          for (final f in folders)
            _Chip(
              label: f.name,
              count: counts.byFolder[f.id] ?? 0,
              selected: filter == NoteFilter.folder(f.id),
              onTap: () => select(NoteFilter.folder(f.id)),
            ),
          _Chip(
            label: l10n.memo_filter_uncategorized,
            count: counts.uncategorized,
            selected: filter == NoteFilter.uncategorized,
            onTap: () => select(NoteFilter.uncategorized),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.count, required this.selected, required this.onTap});

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = l10n.memo_chip_label(label, count);
    final bg = selected ? scheme.inverseSurface : scheme.surfaceContainerLow;
    final fg = selected ? scheme.onInverseSurface : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: Semantics(
        button: true,
        selected: selected,
        label: text,
        excludeSemantics: true,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 220, minHeight: 44),
          child: Material(
            color: bg,
            shape: StadiumBorder(side: selected ? BorderSide.none : BorderSide(color: scheme.outlineVariant)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, color: fg, fontWeight: selected ? FontWeight.w600 : FontWeight.w400),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FolderHeader extends ConsumerWidget {
  const _FolderHeader({required this.folder, required this.count});

  final NoteFolder folder;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.sm, 0),
      child: Row(
        children: [
          Icon(Icons.folder_outlined, size: 18, color: scheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              label: folder.name,
              excludeSemantics: true,
              child: Text(
                folder.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body.copyWith(fontWeight: FontWeight.w700, color: scheme.onSurface),
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () async {
              final name = await promptFolderName(context, ref, initial: folder.name, excludeId: folder.id);
              if (name != null) await ref.read(notesRepositoryProvider).renameFolder(folder.id, name);
            },
            child: Text(l10n.memo_rename_folder),
          ),
          IconButton(
            tooltip: l10n.memo_delete_folder_action,
            color: scheme.error,
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final deleteMemos = await chooseFolderDeletion(context, folder: folder, count: count);
              if (deleteMemos == null) return;
              await ref.read(notesRepositoryProvider).deleteFolder(folder.id, deleteMemos: deleteMemos);
              // 消えたフォルダを選んだままにしない。
              ref.read(noteFilterProvider.notifier).state = NoteFilter.all;
              if (context.mounted) {
                ScaffoldMessenger.maybeOf(context)
                  ?..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(l10n.folder_deleted)));
              }
            },
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.inFolder});

  /// メモが 1 件以上ある（または特定の絞り込み中）ときの空。
  final bool inFolder;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Align(
        alignment: Alignment.topCenter,
        child: ZeroCard(
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.edit_note, size: 24, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  inFolder ? l10n.memo_empty_folder : l10n.memo_empty_all,
                  style: AppTypography.body.copyWith(color: scheme.onSurfaceVariant, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// メモ 1 件のカード。タップで編集、「…」でメニュー。
class MemoCard extends ConsumerWidget {
  const MemoCard({super.key, required this.memo});

  final Memo memo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final title = memo.title.isEmpty ? l10n.memo_untitled : memo.title;
    final preview = NoteLogic.preview(memo.body);
    final date = DateFormat.MMMd(l10n.localeName).format(DateTime.fromMillisecondsSinceEpoch(memo.updatedAt));
    final sub = TextStyle(color: scheme.onSurfaceVariant);
    return ZeroCard(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
          onTap: () => context.push('/history/memo/${memo.id}'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 6, 4, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Semantics(
                      label: '$title. $preview. $date',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: memo.title.isEmpty ? scheme.onSurfaceVariant : scheme.onSurface,
                            ),
                          ),
                          if (preview.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(preview, maxLines: 2, overflow: TextOverflow.ellipsis, style: sub.copyWith(fontSize: 13, height: 1.5)),
                          ],
                          const SizedBox(height: 4),
                          Text(date, style: sub.copyWith(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.memo_actions_label,
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  color: scheme.onSurfaceVariant,
                  icon: const Icon(Icons.more_vert),
                  onPressed: () => _openMenu(context, ref),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openMenu(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(notesRepositoryProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final router = GoRouter.of(context);
    final action = await showMemoActionsSheet(context,
        title: memo.title.isEmpty ? l10n.memo_untitled : memo.title);
    if (action == null || !context.mounted) return;
    switch (action) {
      case MemoAction.rename:
        final t = await promptMemoTitle(context, initial: memo.title, bodyIsBlank: memo.body.trim().isEmpty);
        if (t != null) await repo.renameMemo(memo.id, t);
      case MemoAction.move:
        final choice = await pickFolder(context, ref, current: memo.folderId);
        if (choice != null) await repo.moveMemo(memo.id, choice.folderId);
      case MemoAction.release:
        router.push(ReleasePaths.writeWith(note: releaseDraftFor(title: memo.title, body: memo.body)));
      case MemoAction.delete:
        if (!await confirmDeleteMemo(context)) return;
        await repo.deleteMemo(memo.id);
        messenger
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(l10n.memo_deleted),
            action: SnackBarAction(label: l10n.memo_undo, onPressed: () => repo.restoreMemo(memo)),
          ));
    }
  }
}
