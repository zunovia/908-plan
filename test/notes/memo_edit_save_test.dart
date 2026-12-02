import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/features/notes/data/notes_db.dart';
import 'package:zero_app/features/notes/data/notes_repository.dart';
import 'package:zero_app/features/notes/domain/note_models.dart';
import 'package:zero_app/features/notes/presentation/screens/memo_edit_screen.dart';
import 'package:zero_app/features/notes/providers/notes_providers.dart';

/// 保存・削除を好きなところで止めたり失敗させたりできる保存先。
class _ControlledRepo extends NotesRepository {
  _ControlledRepo(super.db);

  Completer<void>? gate;
  bool failSave = false;
  bool failDelete = false;
  int saveCalls = 0;

  @override
  Future<Memo?> saveMemo({String? id, required String title, required String body, String? folderId}) async {
    saveCalls++;
    if (gate != null) await gate!.future;
    if (failSave) throw StateError('disk full');
    return super.saveMemo(id: id, title: title, body: body, folderId: folderId);
  }

  @override
  Future<void> deleteMemo(String id) async {
    if (failDelete) throw StateError('disk error');
    return super.deleteMemo(id);
  }
}

/// 箱が開いていない保存先（NotesDb.init が失敗したときの状態）。
class _BrokenDb extends NotesDb {
  @override
  Box<Map> get memos => throw StateError('box not open');
  @override
  Box<Map> get folders => throw StateError('box not open');
}

void main() {
  late Directory tmp;
  final db = NotesDb();
  final l10n = lookupAppLocalizations(const Locale('ja'));

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('memo_edit_save');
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

  setUp(() async => db.clearAll());

  late _ControlledRepo repo;
  late GoRouter router;

  Future<void> pump(WidgetTester tester, {String? memoId, bool brokenDb = false}) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    repo = _ControlledRepo(db);
    final container = ProviderContainer(overrides: [
      notesDbProvider.overrideWithValue(brokenDb ? _BrokenDb() : db),
      if (!brokenDb) notesRepositoryProvider.overrideWithValue(repo),
    ]);
    addTearDown(container.dispose);
    router = GoRouter(initialLocation: '/', routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('LIST'))),
      GoRoute(path: '/edit', builder: (_, __) => MemoEditScreen(memoId: memoId)),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) =>
            MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      ),
    ));
    router.push('/edit');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  int memoCount() => db.memos.length;

  testWidgets('「保存」を素早く 2 回押しても 1 件だけできる', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).last, '本文');
    repo.gate = Completer<void>();
    await tester.tap(find.text(l10n.memo_save));
    await tester.pump();
    await tester.tap(find.text(l10n.memo_save));
    await tester.pump();
    expect(repo.saveCalls, 1, reason: '進行中の保存があるうちの 2 回目は無視する');
    repo.gate!.complete();
    await settle(tester);
    expect(memoCount(), 1);
    expect(find.text('LIST'), findsOneWidget);
  });

  testWidgets('保存中に戻っても 1 件だけ（二重に閉じない）', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).last, '本文');
    repo.gate = Completer<void>();
    await tester.tap(find.text(l10n.memo_save));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    expect(repo.saveCalls, 1);
    repo.gate!.complete();
    await settle(tester);
    expect(memoCount(), 1);
    expect(find.text('LIST'), findsOneWidget);
  });

  testWidgets('戻る→（保存中に）もう一度戻る・保存でも 1 件', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).last, '本文');
    repo.gate = Completer<void>();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.tap(find.text(l10n.memo_save));
    await tester.pump();
    expect(repo.saveCalls, 1);
    repo.gate!.complete();
    await settle(tester);
    expect(memoCount(), 1);
  });

  testWidgets('保存に失敗したら閉じず、入力も残り、知らせが出る', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).last, '大事な本文');
    repo.failSave = true;
    await tester.tap(find.text(l10n.memo_save));
    await settle(tester);
    expect(find.text(l10n.memo_save_failed), findsOneWidget);
    expect(find.text('LIST'), findsNothing);
    expect(find.text('大事な本文'), findsOneWidget);
    expect(memoCount(), 0);

    // 直ったらもう一度押して保存できる。
    repo.failSave = false;
    await tester.tap(find.text(l10n.memo_save));
    await settle(tester);
    expect(memoCount(), 1);
    expect(find.text('LIST'), findsOneWidget);
  });

  testWidgets('戻るときの自動保存が失敗したら閉じず、知らせが出る', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).last, '大事な本文');
    repo.failSave = true;
    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);
    expect(find.text(l10n.memo_save_failed), findsOneWidget);
    expect(find.text('LIST'), findsNothing);
    expect(find.text('大事な本文'), findsOneWidget);
  });

  testWidgets('削除に失敗したら閉じず、知らせが出る', (tester) async {
    final saved = await tester.runAsync(() => NotesRepository(db).saveMemo(title: 't', body: 'b'));
    await pump(tester, memoId: saved!.id);
    repo.failDelete = true;
    await tester.tap(find.byTooltip(l10n.memo_actions_label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.memo_action_delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.memo_delete_confirm));
    await settle(tester);
    expect(find.text(l10n.memo_delete_failed), findsOneWidget);
    expect(find.text('LIST'), findsNothing);
    expect(memoCount(), 1);
  });

  testWidgets('保存先が開けていなくても編集画面は落ちず、戻るボタンでもどれる', (tester) async {
    await pump(tester, brokenDb: true);
    expect(tester.takeException(), isNull);
    expect(find.text(l10n.memo_load_failed), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    await tester.pump();
    expect(find.text('LIST'), findsOneWidget);
  });

  testWidgets('メモが見つからないときは、何も出さずに 1 回だけ閉じて一覧へ戻る', (tester) async {
    await pump(tester, memoId: 'no-such-memo');
    await settle(tester);
    expect(find.text('LIST'), findsOneWidget);
    expect(find.byType(MemoEditScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
