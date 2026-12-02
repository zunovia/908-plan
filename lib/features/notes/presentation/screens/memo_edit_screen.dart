// メモの編集画面（全画面）。タイトル＋本文。
// 保存は「保存」ボタン、または戻るときに変更があれば自動で。空のメモ（タイトルも本文も空）は保存しない。

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../../release/presentation/release_ui.dart';
import '../../domain/note_logic.dart';
import '../../domain/note_models.dart';
import '../../providers/notes_providers.dart';
import '../widgets/memo_actions.dart';

class MemoEditScreen extends ConsumerStatefulWidget {
  /// [memoId] が null なら新しいメモ（いま開いているフォルダに入る）。
  const MemoEditScreen({super.key, this.memoId});

  final String? memoId;

  @override
  ConsumerState<MemoEditScreen> createState() => _MemoEditScreenState();
}

class _MemoEditScreenState extends ConsumerState<MemoEditScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  String? _id;
  String? _folderId;
  bool _loaded = false;
  bool _missing = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _id = widget.memoId;
    final repo = ref.read(notesRepositoryProvider);
    if (_id != null) {
      final m = repo.memoById(_id!);
      if (m == null) {
        _missing = true;
      } else {
        _title.text = m.title;
        _body.text = m.body;
        _folderId = m.folderId;
      }
    } else {
      // 新しいメモは、いま開いているフォルダ（すべて・未分類なら未分類）に入る。
      final folders = repo.folders();
      final filter = NoteLogic.validFilter(ref.read(noteFilterProvider), folders);
      _folderId = NoteLogic.folderForNew(filter);
    }
    _loaded = true;
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  /// 保存する。空なら保存せず false。保存したら、そのメモが一覧に見えるよう絞り込みを合わせる。
  Future<bool> _save() async {
    final memo = await ref.read(notesRepositoryProvider).saveMemo(
          id: _id,
          title: _title.text,
          body: _body.text,
          folderId: _folderId,
        );
    if (memo == null) return false;
    _id = memo.id;
    _dirty = false;
    final current = ref.read(noteFilterProvider);
    ref.read(noteFilterProvider.notifier).state = NoteLogic.filterToShow(current, memo.folderId);
    ref.read(historyViewProvider.notifier).state = HistoryView.notes;
    return true;
  }

  Future<void> _onSavePressed() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final router = GoRouter.of(context);
    if (await _save()) {
      router.pop();
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.memo_saved)));
    } else {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.memo_save_empty)));
    }
  }

  Future<void> _onBack() async {
    final router = GoRouter.of(context);
    if (_dirty) {
      try {
        await _save();
      } catch (_) {
        // 保存に失敗しても画面は閉じる（入力は端末内のみで、失敗は稀）。
      }
    }
    if (router.canPop()) router.pop();
  }

  Future<void> _openMenu() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final router = GoRouter.of(context);
    final repo = ref.read(notesRepositoryProvider);
    final action = await showMemoActionsSheet(
      context,
      title: _title.text.trim().isEmpty ? l10n.memo_untitled : _title.text.trim(),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case MemoAction.rename:
        final t = await promptMemoTitle(context, initial: _title.text, bodyIsBlank: _body.text.trim().isEmpty);
        if (t != null) {
          setState(() => _title.text = t);
          _markDirty();
        }
      case MemoAction.move:
        final choice = await pickFolder(context, ref, current: _folderId);
        if (choice != null) {
          setState(() => _folderId = choice.folderId);
          _markDirty();
        }
      case MemoAction.release:
        // 手放すの初回説明が未同意なら、既存の流れで説明へ回り、同意後にこの下書きの書く画面へ戻る。
        router.push(ReleasePaths.writeWith(note: releaseDraftFor(title: _title.text, body: _body.text)));
      case MemoAction.delete:
        if (!await confirmDeleteMemo(context)) return;
        final old = _id == null ? null : repo.memoById(_id!);
        if (_id != null) await repo.deleteMemo(_id!);
        _dirty = false;
        router.pop();
        if (old != null) {
          messenger
            ?..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: Text(l10n.memo_deleted),
              action: SnackBarAction(label: l10n.memo_undo, onPressed: () => repo.restoreMemo(old)),
            ));
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isNew = widget.memoId == null;
    if (_loaded && _missing) {
      // 開こうとしたメモが消えている（取り消し後など）。何も出さずに閉じる。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && GoRouter.of(context).canPop()) GoRouter.of(context).pop();
      });
      return const Scaffold();
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            icon: const Icon(Icons.arrow_back),
            onPressed: _onBack,
          ),
          title: Text(isNew ? l10n.memo_edit_new_title : l10n.memo_edit_title),
          actions: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _onSavePressed,
              child: Text(l10n.memo_save),
            ),
            IconButton(
              tooltip: l10n.memo_actions_label,
              icon: const Icon(Icons.more_vert),
              onPressed: _openMenu,
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
            child: Column(
              children: [
                TextField(
                  controller: _title,
                  maxLines: 1,
                  inputFormatters: [LengthLimitingTextInputFormatter(memoTitleMax)],
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _markDirty(),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(
                    hintText: l10n.memo_title_hint,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
                Divider(height: 1, color: scheme.outlineVariant),
                Expanded(
                  child: TextField(
                    controller: _body,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    keyboardType: TextInputType.multiline,
                    inputFormatters: [LengthLimitingTextInputFormatter(memoBodyMax)],
                    onChanged: (_) => _markDirty(),
                    style: const TextStyle(fontSize: 16, height: 1.6),
                    decoration: InputDecoration(
                      hintText: l10n.memo_body_hint,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
