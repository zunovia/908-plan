// メモ・フォルダの操作ダイアログ（一覧の行と編集画面で共通）。

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_spacing.dart';
import '../../domain/note_logic.dart';
import '../../domain/note_models.dart';
import '../../providers/notes_providers.dart';

/// 「…」メニューの選択肢。
enum MemoAction { rename, move, release, delete }

/// 「…」メニュー（下から出るシート）。[title] はメモの題（省略あり）。
Future<MemoAction?> showMemoActionsSheet(BuildContext context, {required String title}) {
  final l10n = AppLocalizations.of(context);
  final scheme = Theme.of(context).colorScheme;
  Widget tile(IconData icon, String label, MemoAction a, {Color? color}) => ListTile(
        minTileHeight: 52,
        leading: Icon(icon, color: color),
        title: Text(label, style: TextStyle(color: color)),
        onTap: () => Navigator.of(context).pop(a),
      );
  return showModalBottomSheet<MemoAction>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
    ),
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
                ),
              ),
              tile(Icons.edit_outlined, l10n.memo_action_rename, MemoAction.rename),
              tile(Icons.drive_file_move_outline, l10n.memo_action_move, MemoAction.move),
              tile(Icons.spa_outlined, l10n.memo_action_release, MemoAction.release),
              tile(Icons.delete_outline, l10n.memo_action_delete, MemoAction.delete, color: scheme.error),
            ],
          ),
        ),
      ),
    ),
  );
}

String folderIssueText(AppLocalizations l10n, FolderNameIssue issue) => switch (issue) {
      FolderNameIssue.empty => l10n.folder_error_empty,
      FolderNameIssue.tooLong => l10n.folder_error_too_long,
      FolderNameIssue.duplicate => l10n.folder_error_duplicate,
      FolderNameIssue.reserved => l10n.folder_error_reserved,
    };

/// フォルダ名の入力。決まりに合わないときは枠内にエラーを出し、OK を押せなくする。
/// 返すのは整えた名前（キャンセルは null）。[excludeId] は名前変更のとき自分自身。
Future<String?> promptFolderName(
  BuildContext context,
  WidgetRef ref, {
  String? initial,
  String? excludeId,
}) {
  final l10n = AppLocalizations.of(context);
  final others = ref
      .read(notesRepositoryProvider)
      .folders()
      .where((f) => f.id != excludeId)
      .map((f) => f.name)
      .toList();
  return showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(
      title: excludeId == null ? l10n.folder_create_title : l10n.folder_rename_title,
      hint: l10n.folder_name_hint,
      confirmLabel: excludeId == null ? l10n.folder_create_confirm : l10n.folder_rename_confirm,
      initial: initial ?? '',
      maxLength: folderNameMax,
      issueOf: (text) {
        final issue = NoteNames.check(text, others);
        return issue == null ? null : folderIssueText(l10n, issue);
      },
      clean: NoteNames.clean,
    ),
  );
}

/// メモのタイトルを変えるダイアログ（空にはできない）。
Future<String?> promptMemoTitle(BuildContext context, {required String initial, required bool bodyIsBlank}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(
      title: l10n.memo_rename_title,
      hint: l10n.memo_title_hint,
      confirmLabel: l10n.memo_ok,
      initial: initial,
      maxLength: memoTitleMax,
      issueOf: (text) => (bodyIsBlank && NoteNames.cleanTitle(text).isEmpty) ? l10n.folder_error_empty : null,
      clean: NoteNames.cleanTitle,
      allowEmptyHint: true,
    ),
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.hint,
    required this.confirmLabel,
    required this.initial,
    required this.maxLength,
    required this.issueOf,
    required this.clean,
    this.allowEmptyHint = false,
  });

  final String title;
  final String hint;
  final String confirmLabel;
  final String initial;
  final int maxLength;

  /// 問題があれば文言、無ければ null。
  final String? Function(String text) issueOf;
  final String Function(String text) clean;
  final bool allowEmptyHint;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.initial);
  bool _touched = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.issueOf(_c.text) != null) return;
    Navigator.of(context).pop(widget.clean(_c.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final issue = widget.issueOf(_c.text);
    // 何も打っていない最初の状態ではエラーを出さない（OK だけ無効）。
    final showError = issue != null && (_touched || _c.text.isNotEmpty);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _c,
        autofocus: true,
        maxLines: 1,
        inputFormatters: [LengthLimitingTextInputFormatter(widget.maxLength)],
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() => _touched = true),
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: widget.hint,
          errorText: showError ? issue : null,
          errorMaxLines: 3,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.memo_cancel)),
        TextButton(onPressed: issue == null ? _submit : null, child: Text(widget.confirmLabel)),
      ],
    );
  }
}

/// フォルダ選択の結果。[folderId] が null なら未分類。キャンセルは null（結果そのものが無い）。
class FolderChoice {
  const FolderChoice(this.folderId);
  final String? folderId;
}

/// 「別のフォルダへ移す」。未分類も選べる。新しいフォルダもここで作れる。
Future<FolderChoice?> pickFolder(BuildContext context, WidgetRef ref, {required String? current}) async {
  final l10n = AppLocalizations.of(context);
  final repo = ref.read(notesRepositoryProvider);
  final scheme = Theme.of(context).colorScheme;
  final picked = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusSheet)),
    ),
    builder: (c) {
      final folders = repo.folders();
      Widget tile(IconData icon, String label, Object value, {bool selected = false}) => ListTile(
            minTileHeight: 52,
            leading: Icon(icon),
            selected: selected,
            selectedColor: scheme.primary,
            title: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: selected ? const Icon(Icons.check) : null,
            onTap: () => Navigator.of(c).pop(value),
          );
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(AppSpacing.sm, 0, AppSpacing.sm, AppSpacing.md),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
                child: Text(l10n.memo_move_title, style: Theme.of(c).textTheme.titleMedium),
              ),
              tile(Icons.folder_off_outlined, l10n.memo_filter_uncategorized, const FolderChoice(null),
                  selected: current == null),
              for (final f in folders)
                tile(Icons.folder_outlined, f.name, FolderChoice(f.id), selected: current == f.id),
              tile(Icons.create_new_folder_outlined, l10n.memo_move_new_folder, 'new'),
            ],
          ),
        ),
      );
    },
  );
  if (picked is FolderChoice) return picked;
  if (picked == 'new' && context.mounted) {
    final name = await promptFolderName(context, ref);
    if (name == null) return null;
    final r = await repo.createFolder(name);
    return r.isOk ? FolderChoice(r.folder!.id) : null;
  }
  return null;
}

/// メモを削除してよいか確かめる。
Future<bool> confirmDeleteMemo(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final scheme = Theme.of(context).colorScheme;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l10n.memo_delete_title),
      content: Text(l10n.memo_delete_body),
      actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l10n.memo_cancel)),
        TextButton(
          onPressed: () => Navigator.of(c).pop(true),
          style: TextButton.styleFrom(foregroundColor: scheme.error),
          child: Text(l10n.memo_delete_confirm),
        ),
      ],
    ),
  );
  return ok == true;
}

/// フォルダの削除。返すのは「メモも一緒に消すか」（キャンセルは null）。既定は未分類へ移す。
Future<bool?> chooseFolderDeletion(BuildContext context, {required NoteFolder folder, required int count}) {
  final l10n = AppLocalizations.of(context);
  final scheme = Theme.of(context).colorScheme;
  var deleteMemos = false;
  return showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Text(l10n.folder_delete_title(folder.name), maxLines: 2, overflow: TextOverflow.ellipsis),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.folder_delete_body(count)),
              const SizedBox(height: AppSpacing.sm),
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: false,
                groupValue: deleteMemos,
                onChanged: (v) => setState(() => deleteMemos = v ?? false),
                title: Text(l10n.folder_delete_move),
              ),
              RadioListTile<bool>(
                contentPadding: EdgeInsets.zero,
                value: true,
                groupValue: deleteMemos,
                activeColor: scheme.error,
                onChanged: (v) => setState(() => deleteMemos = v ?? false),
                title: Text(l10n.folder_delete_remove, style: TextStyle(color: scheme.error)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(), child: Text(l10n.memo_cancel)),
          TextButton(
            onPressed: () => Navigator.of(c).pop(deleteMemos),
            style: deleteMemos ? TextButton.styleFrom(foregroundColor: scheme.error) : null,
            child: Text(l10n.memo_delete_confirm),
          ),
        ],
      ),
    ),
  );
}

/// 手放すの書く画面へ渡す下書き（本文。無ければタイトル）。書く画面の上限は 300 文字。
String releaseDraftFor({required String title, required String body}) {
  final text = body.trim().isNotEmpty ? body.trim() : title.trim();
  return text.runes.length > 300 ? String.fromCharCodes(text.runes.take(300)) : text;
}
