import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:zero_app/features/notes/data/notes_db.dart';
import 'package:zero_app/features/notes/data/notes_repository.dart';
import 'package:zero_app/features/notes/domain/note_logic.dart';
import 'package:zero_app/features/notes/domain/note_models.dart';

void main() {
  late Directory tmp;
  final db = NotesDb();
  late NotesRepository repo;
  var clock = 1000;
  var seq = 0;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('notes_repo_test');
    Hive.init(tmp.path);
    await Hive.openBox<Map>(NotesDb.memosBoxName, bytes: Uint8List(0));
    await Hive.openBox<Map>(NotesDb.foldersBoxName, bytes: Uint8List(0));
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      await tmp.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    await db.clearAll();
    clock = 1000;
    seq = 0;
    repo = NotesRepository(db, now: () => clock += 10, newId: () => 'id${seq++}');
  });

  group('メモ', () {
    test('作る・読む・更新する', () async {
      final m = (await repo.saveMemo(title: ' 題 ', body: '本文'))!;
      expect(m.title, '題');
      expect(repo.memos().single.body, '本文');
      final created = m.createdAt;
      final u = (await repo.saveMemo(id: m.id, title: '題2', body: '本文2'))!;
      expect(u.id, m.id);
      expect(u.createdAt, created);
      expect(u.updatedAt, greaterThan(created));
      expect(repo.memos().length, 1);
      expect(repo.memos().single.title, '題2');
    });

    test('空のメモは保存しない（新規）', () async {
      expect(await repo.saveMemo(title: '  ', body: '\n \n'), isNull);
      expect(repo.memos(), isEmpty);
    });

    test('既存のメモを空にしても上書きしない', () async {
      final m = (await repo.saveMemo(title: 'a', body: 'b'))!;
      expect(await repo.saveMemo(id: m.id, title: '', body: ''), isNull);
      expect(repo.memoById(m.id)!.title, 'a');
    });

    test('タイトルだけ・本文だけでも保存できる', () async {
      expect(await repo.saveMemo(title: 'だけ', body: ''), isNotNull);
      expect(await repo.saveMemo(title: '', body: '本文だけ'), isNotNull);
      expect(repo.memos().length, 2);
    });

    test('長さの上限（タイトル 80・本文 10,000）で切る', () async {
      final m = (await repo.saveMemo(title: 'あ' * 100, body: 'い' * 10050))!;
      expect(m.title.runes.length, memoTitleMax);
      expect(m.body.runes.length, memoBodyMax);
    });

    test('タイトル変更（本文は変わらない・並びは先頭へ）', () async {
      final a = (await repo.saveMemo(title: 'a', body: 'A'))!;
      await repo.saveMemo(title: 'b', body: 'B');
      await repo.renameMemo(a.id, '  新しい題 ');
      expect(repo.memoById(a.id)!.title, '新しい題');
      expect(repo.memoById(a.id)!.body, 'A');
      expect(repo.memos().first.id, a.id);
    });

    test('本文が空のメモのタイトルは空にできない', () async {
      final a = (await repo.saveMemo(title: 'a', body: ''))!;
      await repo.renameMemo(a.id, '  ');
      expect(repo.memoById(a.id)!.title, 'a');
    });

    test('移動（フォルダへ・未分類へ・無いフォルダは未分類）', () async {
      final f = (await repo.createFolder('仕事')).folder!;
      final m = (await repo.saveMemo(title: 'a', body: 'b'))!;
      final stamp = m.updatedAt;
      await repo.moveMemo(m.id, f.id);
      expect(repo.memoById(m.id)!.folderId, f.id);
      expect(repo.memoById(m.id)!.updatedAt, stamp); // 更新日は動かさない
      await repo.moveMemo(m.id, null);
      expect(repo.memoById(m.id)!.folderId, isNull);
      await repo.moveMemo(m.id, 'nothing');
      expect(repo.memoById(m.id)!.folderId, isNull);
    });

    test('削除と取り消し', () async {
      final m = (await repo.saveMemo(title: 'a', body: 'b'))!;
      await repo.deleteMemo(m.id);
      expect(repo.memos(), isEmpty);
      await repo.restoreMemo(m);
      expect(repo.memoById(m.id)!.title, 'a');
      expect(repo.memoById(m.id)!.createdAt, m.createdAt);
    });

    test('保存時に無いフォルダを指していたら未分類', () async {
      final m = (await repo.saveMemo(title: 'a', body: 'b', folderId: 'ghost'))!;
      expect(m.folderId, isNull);
    });
  });

  group('フォルダ', () {
    test('作成: 整えた名前で保存・作った順', () async {
      final a = (await repo.createFolder('  仕事   用 ')).folder!;
      final b = (await repo.createFolder('家族')).folder!;
      expect(a.name, '仕事 用');
      expect(repo.folders().map((f) => f.id), [a.id, b.id]);
    });

    test('作成: 空・長さ・予約名・重複（正規化）は不可', () async {
      expect((await repo.createFolder('  ')).issue, FolderNameIssue.empty);
      expect((await repo.createFolder('あ' * 31)).issue, FolderNameIssue.tooLong);
      expect((await repo.createFolder('未分類')).issue, FolderNameIssue.reserved);
      await repo.createFolder('Work');
      expect((await repo.createFolder('ｗｏｒｋ')).issue, FolderNameIssue.duplicate);
      expect((await repo.createFolder('ＷＯＲＫ')).issue, FolderNameIssue.duplicate);
      expect(repo.folders().length, 1);
    });

    test('名前変更: 自分と同じ名前（大文字小文字だけ変える）は通り、他と重複は不可', () async {
      final a = (await repo.createFolder('work')).folder!;
      await repo.createFolder('home');
      expect((await repo.renameFolder(a.id, 'Work')).isOk, isTrue);
      expect(repo.folders().first.name, 'Work');
      expect((await repo.renameFolder(a.id, 'HOME')).issue, FolderNameIssue.duplicate);
      expect((await repo.renameFolder(a.id, '')).issue, FolderNameIssue.empty);
      expect((await repo.renameFolder(a.id, 'all')).issue, FolderNameIssue.reserved);
      expect(repo.folders().first.name, 'Work');
    });

    test('削除: 未分類へ移す', () async {
      final f = (await repo.createFolder('仕事')).folder!;
      await repo.saveMemo(title: 'a', body: '1', folderId: f.id);
      await repo.saveMemo(title: 'b', body: '2', folderId: f.id);
      await repo.deleteFolder(f.id, deleteMemos: false);
      expect(repo.folders(), isEmpty);
      expect(repo.memos().length, 2);
      expect(repo.memos().every((m) => m.folderId == null), isTrue);
    });

    test('削除: メモも一緒に消す（他のフォルダのメモは残る）', () async {
      final f = (await repo.createFolder('仕事')).folder!;
      final g = (await repo.createFolder('家族')).folder!;
      await repo.saveMemo(title: 'a', body: '1', folderId: f.id);
      await repo.saveMemo(title: 'b', body: '2', folderId: g.id);
      await repo.saveMemo(title: 'c', body: '3');
      await repo.deleteFolder(f.id, deleteMemos: true);
      expect(repo.memos().map((m) => m.title).toSet(), {'b', 'c'});
      expect(repo.folders().single.id, g.id);
    });
  });

  group('壊れたデータの読み込み', () {
    test('壊れた行は飛ばして残りを返す', () async {
      await db.memos.put('bad1', {'id': 5});
      await db.memos.put('bad2', {'nonsense': true});
      await db.folders.put('badf', {'id': 'badf'});
      final m = (await repo.saveMemo(title: '生きている', body: ''))!;
      expect(repo.memos().map((e) => e.id), [m.id]);
      expect(repo.folders(), isEmpty);
    });
  });

  group('件数と絞り込み中の新規作成', () {
    test('件数: すべて・各フォルダ・未分類', () async {
      final f = (await repo.createFolder('仕事')).folder!;
      await repo.saveMemo(title: 'a', body: '1', folderId: f.id);
      await repo.saveMemo(title: 'b', body: '2');
      await repo.saveMemo(title: 'c', body: '3');
      final c = NoteLogic.counts(repo.memos(), repo.folders());
      expect((c.all, c.uncategorized, c.byFolder[f.id]), (3, 2, 1));
    });

    test('フォルダで絞り込んだまま作ったメモは、そのフォルダの一覧に出る', () async {
      final f = (await repo.createFolder('仕事')).folder!;
      final filter = NoteFilter.folder(f.id);
      final m = (await repo.saveMemo(title: 'a', body: '1', folderId: NoteLogic.folderForNew(filter)))!;
      final shown = NoteLogic.filtered(repo.memos(), repo.folders(), filter);
      expect(shown.map((e) => e.id), [m.id]);
    });

    test('変更の通知（watch）が流れる', () async {
      final events = <void>[];
      final sub = repo.watch().listen(events.add);
      await Future<void>.delayed(Duration.zero);
      await repo.saveMemo(title: 'a', body: '1');
      await repo.createFolder('x');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(events.length, greaterThanOrEqualTo(2));
    });
  });

  test('clearAll で両方の箱が空になる', () async {
    await repo.createFolder('x');
    await repo.saveMemo(title: 'a', body: '1');
    await db.clearAll();
    expect(repo.memos(), isEmpty);
    expect(repo.folders(), isEmpty);
  });
}
