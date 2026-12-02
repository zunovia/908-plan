import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/features/notes/domain/note_logic.dart';
import 'package:zero_app/features/notes/domain/note_models.dart';

Memo memo(String id, {String? folder, int updated = 1, int created = 1, String title = 't', String body = 'b'}) =>
    Memo(id: id, title: title, body: body, folderId: folder, createdAt: created, updatedAt: updated);

NoteFolder folder(String id, String name, {int order = 0}) =>
    NoteFolder(id: id, name: name, createdAt: order, order: order);

void main() {
  group('名前の整え方', () {
    test('前後の空白を除き、連続する空白を 1 つにする', () {
      expect(NoteNames.clean('  仕事   の\u3000メモ  '), '仕事 の メモ');
    });

    test('制御文字と改行を除く', () {
      expect(NoteNames.clean('a\u0000b\u0007c'), 'abc');
      expect(NoteNames.clean('a\nb\tc'), 'a b c');
      expect(NoteNames.clean('a\u200Bb'), 'ab');
    });

    test('全角英数・大文字小文字を区別しない鍵', () {
      expect(NoteNames.foldKey('ＡＢＣ１２３'), NoteNames.foldKey('abc123'));
      expect(NoteNames.foldKey('Work'), NoteNames.foldKey('wORK'));
    });
  });

  group('名前の検査', () {
    test('空は不可', () {
      expect(NoteNames.check('   ', const []), FolderNameIssue.empty);
      expect(NoteNames.check('\u0000', const []), FolderNameIssue.empty);
    });

    test('30 文字まで（31 文字は不可）', () {
      expect(NoteNames.check('あ' * 30, const []), isNull);
      expect(NoteNames.check('あ' * 31, const []), FolderNameIssue.tooLong);
    });

    test('大文字小文字・全角半角・空白の違いだけの重複は不可', () {
      expect(NoteNames.check('work', ['Work']), FolderNameIssue.duplicate);
      expect(NoteNames.check('ＷＯＲＫ', ['work']), FolderNameIssue.duplicate);
      expect(NoteNames.check(' work  ', ['work']), FolderNameIssue.duplicate);
      expect(NoteNames.check('work2', ['work']), isNull);
    });

    test('予約名は不可（4 言語の表示名と言い換え）', () {
      for (final n in ['すべて', '未分類', 'All', 'ALL', 'Unfiled', 'Todas', 'Sin carpeta', 'Sem pasta', 'ＡＬＬ']) {
        expect(NoteNames.check(n, const []), FolderNameIssue.reserved, reason: n);
      }
      expect(NoteNames.check('すべての仕事', const []), isNull);
    });
  });

  group('保存形式', () {
    test('Memo の往復と版', () {
      final m = memo('a', folder: 'f', updated: 5, created: 3);
      expect(m.toMap()['v'], notesSchemaVersion);
      final back = Memo.fromMap(m.toMap())!;
      expect(back.id, 'a');
      expect(back.folderId, 'f');
      expect(back.updatedAt, 5);
      expect(back.createdAt, 3);
    });

    test('壊れた・知らない形は null で落ちない', () {
      expect(Memo.fromMap(null), isNull);
      expect(Memo.fromMap('x'), isNull);
      expect(Memo.fromMap({'id': 1}), isNull);
      expect(Memo.fromMap({'id': 'a'}), isNull); // createdAt が無い
      expect(Memo.fromMap({'id': 'a', 'createdAt': 'x'}), isNull);
      expect(Memo.fromMap({'id': 'a', 'createdAt': 1, 'title': 5}), isNull);
      expect(NoteFolder.fromMap({'id': 'f', 'name': '', 'createdAt': 1}), isNull);
      expect(NoteFolder.fromMap({'id': 'f', 'name': 3, 'createdAt': 1}), isNull);
      expect(NoteFolder.fromMap([]), isNull);
    });

    test('足りない項目は既定値で読む（将来の版・欠けた値）', () {
      final m = Memo.fromMap({'id': 'a', 'createdAt': 4, 'v': 99, 'extra': true})!;
      expect(m.title, '');
      expect(m.body, '');
      expect(m.folderId, isNull);
      expect(m.updatedAt, 4);
    });
  });

  group('並び・絞り込み・件数', () {
    final folders = [folder('f1', '仕事'), folder('f2', '家族', order: 1)];
    final memos = [
      memo('a', folder: 'f1', updated: 10),
      memo('b', folder: 'f2', updated: 30),
      memo('c', updated: 20),
      memo('d', folder: 'gone', updated: 5), // フォルダが無い → 未分類扱い
    ];

    test('新しい順', () {
      expect(NoteLogic.sorted(memos).map((m) => m.id), ['b', 'c', 'a', 'd']);
    });

    test('件数: すべて・未分類・各フォルダ', () {
      final c = NoteLogic.counts(memos, folders);
      expect(c.all, 4);
      expect(c.uncategorized, 2);
      expect(c.byFolder, {'f1': 1, 'f2': 1});
    });

    test('絞り込み', () {
      expect(NoteLogic.filtered(memos, folders, NoteFilter.all).length, 4);
      expect(NoteLogic.filtered(memos, folders, NoteFilter.uncategorized).map((m) => m.id), ['c', 'd']);
      expect(NoteLogic.filtered(memos, folders, const NoteFilter.folder('f1')).map((m) => m.id), ['a']);
    });

    test('消えたフォルダを選んだままなら「すべて」へ', () {
      expect(NoteLogic.validFilter(const NoteFilter.folder('zzz'), folders), NoteFilter.all);
      expect(NoteLogic.validFilter(const NoteFilter.folder('f1'), folders), const NoteFilter.folder('f1'));
    });

    test('新しいメモは今のフォルダへ（すべて・未分類なら未分類）', () {
      expect(NoteLogic.folderForNew(NoteFilter.all), isNull);
      expect(NoteLogic.folderForNew(NoteFilter.uncategorized), isNull);
      expect(NoteLogic.folderForNew(const NoteFilter.folder('f1')), 'f1');
    });

    test('保存後に作ったメモが見える絞り込み', () {
      expect(NoteLogic.filterToShow(NoteFilter.all, 'f1'), NoteFilter.all);
      expect(NoteLogic.filterToShow(const NoteFilter.folder('f1'), 'f1'), const NoteFilter.folder('f1'));
      expect(NoteLogic.filterToShow(const NoteFilter.folder('f1'), 'f2'), const NoteFilter.folder('f2'));
      expect(NoteLogic.filterToShow(const NoteFilter.folder('f1'), null), NoteFilter.uncategorized);
      expect(NoteLogic.filterToShow(NoteFilter.uncategorized, 'f1'), const NoteFilter.folder('f1'));
    });
  });
}
