import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/notes_db.dart';
import '../data/notes_repository.dart';
import '../domain/note_models.dart';

/// main() で NotesDb.init() の後に必ず override する。
final notesDbProvider = Provider<NotesDb>((ref) {
  throw StateError('notesDbProvider must be overridden in main() after NotesDb.init()');
});

final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  return NotesRepository(ref.watch(notesDbProvider));
});

/// メモ一覧の状態。null = 読み込み中、空リスト = メモ 0 件（区別する）。
class NotesData {
  const NotesData({required this.memos, required this.folders});
  final List<Memo> memos;
  final List<NoteFolder> folders;
}

/// メモとフォルダ（変わるたびに流れる）。読み込み中は AsyncLoading。
final notesDataProvider = StreamProvider<NotesData>((ref) async* {
  final repo = ref.watch(notesRepositoryProvider);
  NotesData read() => NotesData(memos: repo.memos(), folders: repo.folders());
  yield read();
  await for (final _ in repo.watch()) {
    yield read();
  }
});

/// 記録タブの「カレンダー｜メモ」。タブを移っても保つ。
enum HistoryView { calendar, notes }

final historyViewProvider = StateProvider<HistoryView>((ref) => HistoryView.calendar);

/// メモ一覧の絞り込み（タブを移っても保つ）。
final noteFilterProvider = StateProvider<NoteFilter>((ref) => NoteFilter.all);
