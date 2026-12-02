// メモとフォルダの決まり（純 Dart）: 名前の整え方と検査、並べ替え、絞り込み、件数。

import 'note_models.dart';

/// フォルダ名の検査結果。
enum FolderNameIssue { empty, tooLong, duplicate, reserved }

/// 名前の決まり。
abstract final class NoteNames {
  /// 前後の空白を除き、連続する空白を 1 つにし、制御文字を除く。
  static String clean(String input) {
    // 改行・タブなどの空白類は先に空白 1 つへ。残った制御文字は取り除く。
    var s = input.replaceAll(RegExp(r'[\s\u3000]+'), ' ');
    s = s.replaceAll(RegExp(r'[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060\uFEFF]'), '');
    return s.replaceAll(RegExp(r' {2,}'), ' ').trim();
  }

  /// 重複判定用の簡易正規化（NFKC の代わり）: 全角英数・記号→半角、全角空白→空白、小文字化。
  static String foldKey(String input) {
    final out = StringBuffer();
    for (final r in clean(input).runes) {
      if (r >= 0xFF01 && r <= 0xFF5E) {
        out.writeCharCode(r - 0xFEE0);
      } else if (r == 0x3000) {
        out.write(' ');
      } else {
        out.writeCharCode(r);
      }
    }
    return out.toString().toLowerCase();
  }

  /// 画面の「すべて」「未分類」と紛らわしい名前（4 言語の表示名と、よくある言い換え）。
  static final Set<String> reserved = {
    'すべて', '全て', '全部', '未分類',
    'all', 'unfiled', 'uncategorized', 'uncategorised',
    'todas', 'todos', 'sin carpeta', 'sin clasificar', 'sin categoría', 'sin categoria',
    'sem pasta', 'sem categoria', 'não categorizado', 'nao categorizado',
  }.map(foldKey).toSet();

  /// 名前を検査する。問題が無ければ null。[others] は自分以外の既存フォルダ名。
  static FolderNameIssue? check(String input, Iterable<String> others) {
    final name = clean(input);
    if (name.isEmpty) return FolderNameIssue.empty;
    if (name.runes.length > folderNameMax) return FolderNameIssue.tooLong;
    final key = foldKey(name);
    if (reserved.contains(key)) return FolderNameIssue.reserved;
    if (others.any((o) => foldKey(o) == key)) return FolderNameIssue.duplicate;
    return null;
  }

  /// タイトルの整え方（前後の空白・改行を 1 つの空白に）。
  static String cleanTitle(String input) {
    final s = input.replaceAll(RegExp(r'[\r\n\t]+'), ' ').replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]'), '');
    final t = s.trim();
    return t.runes.length > memoTitleMax ? String.fromCharCodes(t.runes.take(memoTitleMax)) : t;
  }
}

/// 一覧の並べ方と絞り込み。
abstract final class NoteLogic {
  /// 新しい順（更新日が同じなら作成日、それも同じなら id で安定）。
  static List<Memo> sorted(Iterable<Memo> memos) {
    final list = memos.toList();
    list.sort((a, b) {
      final c = b.updatedAt.compareTo(a.updatedAt);
      if (c != 0) return c;
      final d = b.createdAt.compareTo(a.createdAt);
      return d != 0 ? d : a.id.compareTo(b.id);
    });
    return list;
  }

  /// 作った順（order、同じなら作成日、id）。
  static List<NoteFolder> sortedFolders(Iterable<NoteFolder> folders) {
    final list = folders.toList();
    list.sort((a, b) {
      final c = a.order.compareTo(b.order);
      if (c != 0) return c;
      final d = a.createdAt.compareTo(b.createdAt);
      return d != 0 ? d : a.id.compareTo(b.id);
    });
    return list;
  }

  /// フォルダが無いのに folderId が残っているメモは未分類として扱う。
  static String? effectiveFolderId(Memo memo, Set<String> folderIds) {
    final id = memo.folderId;
    return (id != null && folderIds.contains(id)) ? id : null;
  }

  static List<Memo> filtered(Iterable<Memo> memos, Iterable<NoteFolder> folders, NoteFilter filter) {
    final ids = folders.map((f) => f.id).toSet();
    final out = memos.where((m) {
      final f = effectiveFolderId(m, ids);
      switch (filter.kind) {
        case NoteFilterKind.all:
          return true;
        case NoteFilterKind.uncategorized:
          return f == null;
        case NoteFilterKind.folder:
          return f == filter.folderId;
      }
    });
    return sorted(out);
  }

  /// 件数。すべて・未分類・各フォルダ。
  static NoteCounts counts(Iterable<Memo> memos, Iterable<NoteFolder> folders) {
    final ids = folders.map((f) => f.id).toSet();
    var uncategorized = 0;
    var total = 0;
    final per = <String, int>{for (final id in ids) id: 0};
    for (final m in memos) {
      total++;
      final f = effectiveFolderId(m, ids);
      if (f == null) {
        uncategorized++;
      } else {
        per[f] = (per[f] ?? 0) + 1;
      }
    }
    return NoteCounts(all: total, uncategorized: uncategorized, byFolder: per);
  }

  /// 絞り込み中に消えたフォルダを選んだままなら「すべて」へ戻す。
  static NoteFilter validFilter(NoteFilter filter, Iterable<NoteFolder> folders) {
    if (filter.kind != NoteFilterKind.folder) return filter;
    return folders.any((f) => f.id == filter.folderId) ? filter : NoteFilter.all;
  }

  /// 新しいメモを入れるフォルダ（すべて・未分類なら未分類）。
  static String? folderForNew(NoteFilter filter) => filter.kind == NoteFilterKind.folder ? filter.folderId : null;

  /// 保存後に一覧で見えるようにする絞り込み。いまの絞り込みに入るならそのまま、入らなければメモのフォルダ。
  static NoteFilter filterToShow(NoteFilter current, String? memoFolderId) {
    switch (current.kind) {
      case NoteFilterKind.all:
        return current;
      case NoteFilterKind.uncategorized:
        return memoFolderId == null ? current : NoteFilter.folder(memoFolderId);
      case NoteFilterKind.folder:
        if (current.folderId == memoFolderId) return current;
        return memoFolderId == null ? NoteFilter.uncategorized : NoteFilter.folder(memoFolderId);
    }
  }

  /// 一覧用の冒頭 1〜2 行（改行を詰める）。タイトルが空なら本文の最初の行がタイトル代わりになる側で扱う。
  static String preview(String body) => body.replaceAll(RegExp(r'\s+'), ' ').trim();
}

class NoteCounts {
  const NoteCounts({required this.all, required this.uncategorized, required this.byFolder});
  final int all;
  final int uncategorized;
  final Map<String, int> byFolder;
}
