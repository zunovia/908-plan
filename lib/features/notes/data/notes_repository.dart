// メモとフォルダの読み書き。画面は箱を直接触らない。

import 'dart:async';
import 'dart:math';

import 'package:hive_ce/hive_ce.dart';

import '../domain/note_logic.dart';
import '../domain/note_models.dart';
import 'notes_db.dart';

/// フォルダ作成・名前変更の結果。
class FolderResult {
  const FolderResult.ok(this.folder) : issue = null;
  const FolderResult.error(this.issue) : folder = null;

  final NoteFolder? folder;
  final FolderNameIssue? issue;
  bool get isOk => folder != null;
}

class NotesRepository {
  NotesRepository(this._db, {int Function()? now, String Function()? newId})
      : _now = now ?? _systemNow,
        _newId = newId ?? _randomId;

  final NotesDb _db;
  final int Function() _now;
  final String Function() _newId;

  static int _systemNow() => DateTime.now().millisecondsSinceEpoch;
  static final Random _rng = Random();
  static String _randomId() =>
      '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rng.nextInt(1 << 32).toRadixString(36)}';

  /// 変わるたびに流れる（購読中だけ箱を見張る）。
  Stream<void> watch() {
    StreamSubscription<BoxEvent>? a;
    StreamSubscription<BoxEvent>? b;
    late final StreamController<void> controller;
    controller = StreamController<void>(
      onListen: () {
        a = _db.memos.watch().listen((_) => controller.add(null));
        b = _db.folders.watch().listen((_) => controller.add(null));
      },
      onCancel: () async {
        await a?.cancel();
        await b?.cancel();
      },
    );
    return controller.stream;
  }

  // ---- 読む ----

  /// 新しい順。壊れた値は飛ばす。
  List<Memo> memos() => NoteLogic.sorted(_db.memos.values.map(Memo.fromMap).whereType<Memo>());

  List<NoteFolder> folders() => NoteLogic.sortedFolders(_db.folders.values.map(NoteFolder.fromMap).whereType<NoteFolder>());

  Memo? memoById(String id) => Memo.fromMap(_db.memos.get(id));

  // ---- メモ ----

  /// メモを保存する。新規（[id] が null）で中身が空なら保存せず null。
  /// 既存のメモを空にした場合も上書きしない（null。消すのは「削除」から）。
  Future<Memo?> saveMemo({String? id, required String title, required String body, String? folderId}) async {
    final cleanTitle = NoteNames.cleanTitle(title);
    final cleanBody = body.length > memoBodyMax ? String.fromCharCodes(body.runes.take(memoBodyMax)) : body;
    if (cleanTitle.isEmpty && cleanBody.trim().isEmpty) return null;
    final now = _now();
    final old = id == null ? null : memoById(id);
    final memo = Memo(
      id: old?.id ?? id ?? _newId(),
      title: cleanTitle,
      body: cleanBody,
      folderId: await _existingFolderOrNull(folderId),
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
    );
    await _db.memos.put(memo.id, memo.toMap());
    return memo;
  }

  Future<void> renameMemo(String id, String title) async {
    final m = memoById(id);
    final t = NoteNames.cleanTitle(title);
    if (m == null) return;
    // タイトルも本文も空になる名前変更はしない。
    if (t.isEmpty && m.body.trim().isEmpty) return;
    await _db.memos.put(id, m.copyWith(title: t, updatedAt: _now()).toMap());
  }

  /// 別のフォルダへ移す。[folderId] が null なら未分類。更新日は変えない（並びが飛ばないように）。
  Future<void> moveMemo(String id, String? folderId) async {
    final m = memoById(id);
    if (m == null) return;
    await _db.memos.put(id, m.copyWith(folderId: await _existingFolderOrNull(folderId)).toMap());
  }

  Future<void> deleteMemo(String id) => _db.memos.delete(id);

  /// 削除の取り消し（元の id・日付のまま戻す。フォルダが消えていたら未分類）。
  Future<void> restoreMemo(Memo memo) async {
    final folder = await _existingFolderOrNull(memo.folderId);
    await _db.memos.put(memo.id, memo.copyWith(folderId: folder).toMap());
  }

  Future<String?> _existingFolderOrNull(String? id) async {
    if (id == null) return null;
    return _db.folders.containsKey(id) ? id : null;
  }

  // ---- フォルダ ----

  Future<FolderResult> createFolder(String name) async {
    final existing = folders();
    final issue = NoteNames.check(name, existing.map((f) => f.name));
    if (issue != null) return FolderResult.error(issue);
    final now = _now();
    final order = existing.isEmpty ? 0 : existing.map((f) => f.order).reduce(max) + 1;
    final folder = NoteFolder(id: _newId(), name: NoteNames.clean(name), createdAt: now, order: order);
    await _db.folders.put(folder.id, folder.toMap());
    return FolderResult.ok(folder);
  }

  Future<FolderResult> renameFolder(String id, String name) async {
    final existing = folders();
    final current = existing.where((f) => f.id == id).firstOrNull;
    if (current == null) return const FolderResult.error(FolderNameIssue.empty);
    final issue = NoteNames.check(name, existing.where((f) => f.id != id).map((f) => f.name));
    if (issue != null) return FolderResult.error(issue);
    final renamed = current.copyWith(name: NoteNames.clean(name));
    await _db.folders.put(id, renamed.toMap());
    return FolderResult.ok(renamed);
  }

  /// フォルダを消す。[deleteMemos] が false なら中のメモは未分類へ移す。
  /// 先にメモを動かす／消してからフォルダを消す順（途中で失敗してもメモが消えない）。
  Future<void> deleteFolder(String id, {required bool deleteMemos}) async {
    for (final m in memos().where((m) => m.folderId == id)) {
      if (deleteMemos) {
        await _db.memos.delete(m.id);
      } else {
        await _db.memos.put(m.id, m.copyWith(folderId: null).toMap());
      }
    }
    await _db.folders.delete(id);
  }
}
