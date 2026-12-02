// メモとフォルダの端末内保存（Hive の Box<Map> に JSON Map）。手放す記録（ReleaseDb）と同じ流儀。
// 暗号化はしない・Android の自動バックアップの設定も既存のまま（手放す記録と揃える）。
//
// main.dart: `final notesDb = NotesDb(); await notesDb.init();` → notesDbProvider を override。

import 'package:hive_ce/hive_ce.dart';

class NotesDb {
  static const String memosBoxName = 'notes';
  static const String foldersBoxName = 'note_folders';

  /// 2 つの箱を開く。Hive.init / Hive.initFlutter の後に呼ぶ。
  Future<void> init() async {
    await Hive.openBox<Map>(memosBoxName);
    await Hive.openBox<Map>(foldersBoxName);
  }

  Box<Map> get memos => Hive.box<Map>(memosBoxName);
  Box<Map> get folders => Hive.box<Map>(foldersBoxName);

  /// アカウント削除用: 2 つの箱を空にする。
  Future<void> clearAll() async {
    await memos.clear();
    await folders.clear();
  }
}
