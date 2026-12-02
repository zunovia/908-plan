import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/features/history/presentation/screens/history_screen.dart';
import 'package:zero_app/features/history/providers/history_provider.dart';
import 'package:zero_app/features/notes/data/notes_db.dart';
import 'package:zero_app/features/notes/data/notes_repository.dart';
import 'package:zero_app/features/notes/domain/note_models.dart';
import 'package:zero_app/features/notes/presentation/screens/memo_edit_screen.dart';
import 'package:zero_app/features/notes/presentation/widgets/notes_view.dart';
import 'package:zero_app/features/notes/providers/notes_providers.dart';

class _FakeHistory extends HistoryNotifier {
  @override
  HistoryState build() => const HistoryState();
}

void main() {
  late Directory tmp;
  final db = NotesDb();
  final l10n = lookupAppLocalizations(const Locale('ja'));
  var seq = 0;

  setUpAll(() async {
    tmp = await Directory.systemTemp.createTemp('notes_widgets');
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
    seq = 0;
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  late ProviderContainer container;
  late GoRouter router;

  Future<void> pump(WidgetTester tester, {HistoryView view = HistoryView.notes, double textScale = 1.0}) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    container = ProviderContainer(overrides: [
      notesDbProvider.overrideWithValue(db),
      historyProvider.overrideWith(_FakeHistory.new),
      historyReleaseCountsProvider.overrideWith((ref) => Stream.value(const <DateTime, int>{})),
    ]);
    addTearDown(container.dispose);
    container.read(historyViewProvider.notifier).state = view;
    router = GoRouter(
      initialLocation: '/history',
      routes: [
        GoRoute(
          path: '/history',
          builder: (_, __) => const HistoryScreen(),
          routes: [
            GoRoute(path: 'memo/new', builder: (_, __) => const MemoEditScreen()),
            GoRoute(path: 'memo/:id', builder: (_, s) => MemoEditScreen(memoId: s.pathParameters['id'])),
          ],
        ),
        GoRoute(path: '/release/write', builder: (_, s) => Scaffold(body: Text('WRITE ${s.uri.queryParameters['note']}'))),
      ],
    );
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) =>
            MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(disableAnimations: true, textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
      ),
    ));
    await settle(tester);
  }

  NotesRepository newRepo() => NotesRepository(db, newId: () => 'id${seq++}');

  Future<({NoteFolder work, Memo a, Memo b, Memo c})> seed(WidgetTester tester) async {
    final repo = newRepo();
    return (await tester.runAsync(() async {
      final work = (await repo.createFolder('仕事')).folder!;
      final a = (await repo.saveMemo(title: '会議のこと', body: '結論を先に', folderId: work.id))!;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final b = (await repo.saveMemo(title: '買い物', body: 'パン'))!;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final c = (await repo.saveMemo(title: '散歩', body: '公園'))!;
      return (work: work, a: a, b: b, c: c);
    }))!;
  }

  testWidgets('切り替え: カレンダー側にはメモの部品が無く、メモ側で空の表示と「メモを書く」が出る', (tester) async {
    await pump(tester, view: HistoryView.calendar);
    expect(find.text(l10n.history_legend), findsOneWidget);
    expect(find.text(l10n.memo_new), findsNothing);

    await tester.tap(find.text(l10n.history_view_notes));
    await settle(tester);
    expect(find.text(l10n.memo_empty_all), findsOneWidget);
    expect(find.text(l10n.memo_new), findsOneWidget);
    expect(find.byTooltip(l10n.memo_new_folder), findsOneWidget);
    expect(container.read(historyViewProvider), HistoryView.notes);

    await tester.tap(find.text(l10n.history_view_calendar));
    await settle(tester);
    expect(find.text(l10n.history_legend), findsOneWidget);
  });

  testWidgets('メモ一覧: チップの件数・新しい順・フォルダで絞り込み', (tester) async {
    await pump(tester);
    final s = await seed(tester);
    await settle(tester);

    expect(find.text('すべて 3'), findsOneWidget);
    expect(find.text('仕事 1'), findsOneWidget);
    expect(find.text('未分類 2'), findsOneWidget);
    // 新しい順: 散歩 → 買い物 → 会議のこと
    final y = ['散歩', '買い物', '会議のこと'].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
    expect(y[0], lessThan(y[1]));
    expect(y[1], lessThan(y[2]));

    await tester.tap(find.text('仕事 1'));
    await settle(tester);
    expect(find.text('会議のこと'), findsOneWidget);
    expect(find.text('散歩'), findsNothing);
    expect(find.text(l10n.memo_rename_folder), findsOneWidget);
    expect(container.read(noteFilterProvider), NoteFilter.folder(s.work.id));
  });

  testWidgets('空の状態: フォルダ内が 0 件', (tester) async {
    await pump(tester);
    final repo = newRepo();
    final f = (await tester.runAsync(() => repo.createFolder('空の箱')))!.folder!;
    await settle(tester);
    await tester.tap(find.text('空の箱 0'));
    await settle(tester);
    expect(find.text(l10n.memo_empty_folder), findsOneWidget);
    expect(container.read(noteFilterProvider), NoteFilter.folder(f.id));
  });

  testWidgets('「…」メニュー: 4 つの項目と、削除（確認→取り消し）', (tester) async {
    await pump(tester);
    await seed(tester);
    await settle(tester);

    await tester.tap(find.byTooltip(l10n.memo_actions_label).first);
    await settle(tester);
    expect(find.text(l10n.memo_action_rename), findsOneWidget);
    expect(find.text(l10n.memo_action_move), findsOneWidget);
    expect(find.text(l10n.memo_action_release), findsOneWidget);
    expect(find.text(l10n.memo_action_delete), findsOneWidget);

    await tester.tap(find.text(l10n.memo_action_delete));
    await settle(tester);
    expect(find.text(l10n.memo_delete_title), findsOneWidget);
    await tester.tap(find.text(l10n.memo_delete_confirm));
    await settle(tester);
    expect(find.text('散歩'), findsNothing); // いちばん新しい 1 件
    expect(find.text('すべて 2'), findsOneWidget);
    expect(find.text(l10n.memo_deleted), findsOneWidget);

    await tester.tap(find.text(l10n.memo_undo));
    await settle(tester);
    expect(find.text('散歩'), findsOneWidget);
    expect(find.text('すべて 3'), findsOneWidget);
  });

  testWidgets('「…」メニュー: 名前を変える', (tester) async {
    await pump(tester);
    await seed(tester);
    await settle(tester);
    await tester.tap(find.byTooltip(l10n.memo_actions_label).first);
    await settle(tester);
    await tester.tap(find.text(l10n.memo_action_rename));
    await settle(tester);
    await tester.enterText(find.byType(TextField), '朝の散歩');
    await tester.pump();
    await tester.tap(find.text(l10n.memo_ok));
    await settle(tester);
    expect(find.text('朝の散歩'), findsOneWidget);
    expect(find.text('散歩'), findsNothing);
  });

  testWidgets('「…」メニュー: 別のフォルダへ移す（未分類も選べる）', (tester) async {
    await pump(tester);
    await seed(tester);
    await settle(tester);
    await tester.tap(find.byTooltip(l10n.memo_actions_label).first); // 散歩（未分類）
    await settle(tester);
    await tester.tap(find.text(l10n.memo_action_move));
    await settle(tester);
    expect(find.text(l10n.memo_move_new_folder), findsOneWidget);
    expect(find.text(l10n.memo_filter_uncategorized), findsOneWidget);
    await tester.tap(find.text('仕事'));
    await settle(tester);
    expect(find.text('仕事 2'), findsOneWidget);
    expect(find.text('未分類 1'), findsOneWidget);
  });

  testWidgets('「…」メニュー: 手放すへ本文を下書きとして渡す', (tester) async {
    await pump(tester);
    await seed(tester);
    await settle(tester);
    await tester.tap(find.byTooltip(l10n.memo_actions_label).first);
    await settle(tester);
    await tester.tap(find.text(l10n.memo_action_release));
    await settle(tester);
    expect(find.text('WRITE 公園'), findsOneWidget);
  });

  testWidgets('フォルダ削除: 選択ダイアログ（既定は未分類へ移す）', (tester) async {
    await pump(tester);
    final s = await seed(tester);
    await settle(tester);
    await tester.tap(find.text('仕事 1'));
    await settle(tester);
    await tester.tap(find.byTooltip(l10n.memo_delete_folder_action));
    await settle(tester);
    expect(find.text(l10n.folder_delete_move), findsOneWidget);
    expect(find.text(l10n.folder_delete_remove), findsOneWidget);
    final moveRadio = tester.widget<RadioListTile<bool>>(find.byType(RadioListTile<bool>).first);
    expect(moveRadio.groupValue, isFalse);
    await tester.tap(find.text(l10n.memo_delete_confirm));
    await settle(tester);
    // メモは残り、未分類へ。絞り込みは「すべて」へ戻る。
    expect(container.read(noteFilterProvider), NoteFilter.all);
    expect(find.text('すべて 3'), findsOneWidget);
    expect(find.text('未分類 3'), findsOneWidget);
    expect(find.text('会議のこと'), findsOneWidget);
    expect(newRepo().memoById(s.a.id)!.folderId, isNull);
  });

  testWidgets('フォルダ削除: 一緒に消す', (tester) async {
    await pump(tester);
    await seed(tester);
    await settle(tester);
    await tester.tap(find.text('仕事 1'));
    await settle(tester);
    await tester.tap(find.byTooltip(l10n.memo_delete_folder_action));
    await settle(tester);
    await tester.tap(find.text(l10n.folder_delete_remove));
    await tester.pump();
    await tester.tap(find.text(l10n.memo_delete_confirm));
    await settle(tester);
    expect(find.text('会議のこと'), findsNothing);
    expect(find.text('すべて 2'), findsOneWidget);
  });

  testWidgets('フォルダ作成: 予約名・空はインラインでエラー、OK が無効', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip(l10n.memo_new_folder));
    await settle(tester);
    TextButton ok() => tester.widget<TextButton>(find.widgetWithText(TextButton, l10n.folder_create_confirm));
    expect(ok().onPressed, isNull); // 何も打っていない
    await tester.enterText(find.byType(TextField), '未分類');
    await tester.pump();
    expect(find.text(l10n.folder_error_reserved), findsOneWidget);
    expect(ok().onPressed, isNull);
    await tester.enterText(find.byType(TextField), '仕事');
    await tester.pump();
    expect(find.text(l10n.folder_error_reserved), findsNothing);
    expect(ok().onPressed, isNotNull);
    await tester.tap(find.widgetWithText(TextButton, l10n.folder_create_confirm));
    await settle(tester);
    expect(find.text('仕事 0'), findsWidgets);
  });

  testWidgets('フォルダ名は 30 文字で入力が止まる', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip(l10n.memo_new_folder));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'あ' * 40);
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text.length, 30);
  });

  testWidgets('絞り込み中に新しいメモを書いて保存すると、そのフォルダの一覧に見える', (tester) async {
    await pump(tester);
    final s = await seed(tester);
    await settle(tester);
    await tester.tap(find.text('仕事 1'));
    await settle(tester);

    await tester.tap(find.text(l10n.memo_new));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, l10n.memo_title_hint), '新しい案');
    await tester.enterText(find.widgetWithText(TextField, l10n.memo_body_hint), '中身');
    await tester.pump();
    await tester.tap(find.text(l10n.memo_save));
    await settle(tester);

    expect(container.read(noteFilterProvider), NoteFilter.folder(s.work.id));
    expect(find.text('新しい案'), findsOneWidget);
    expect(find.text('仕事 2'), findsOneWidget);
  });

  testWidgets('未分類で絞り込み中に作ったメモは未分類に入り、一覧に見える', (tester) async {
    await pump(tester);
    await seed(tester);
    await settle(tester);
    await tester.tap(find.text('未分類 2'));
    await settle(tester);
    await tester.tap(find.text(l10n.memo_new));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, l10n.memo_body_hint), '本文だけ');
    await tester.pump();
    await tester.tap(find.text(l10n.memo_save));
    await settle(tester);
    expect(find.text('本文だけ'), findsOneWidget);
    expect(find.text('未分類 3'), findsOneWidget);
  });

  testWidgets('空のメモは保存されない（保存ボタンで案内、戻っても作られない）', (tester) async {
    await pump(tester);
    await tester.tap(find.text(l10n.memo_new));
    await settle(tester);
    await tester.tap(find.text(l10n.memo_save));
    await settle(tester);
    expect(find.text(l10n.memo_save_empty), findsOneWidget);
    expect(newRepo().memos(), isEmpty);

    await tester.enterText(find.widgetWithText(TextField, l10n.memo_body_hint), '  ');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);
    expect(newRepo().memos(), isEmpty);
    expect(find.text(l10n.memo_empty_all), findsOneWidget);
  });

  testWidgets('戻るとき、変更があれば自動で保存される', (tester) async {
    await pump(tester);
    await tester.tap(find.text(l10n.memo_new));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, l10n.memo_title_hint), '自動保存');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await settle(tester);
    expect(find.text('自動保存'), findsOneWidget);
    expect(newRepo().memos().single.title, '自動保存');
  });

  testWidgets('文字を2倍にしても一覧が崩れない（長い名前は省略）', (tester) async {
    await pump(tester, textScale: 2.0);
    final repo = newRepo();
    await tester.runAsync(() async {
      await repo.createFolder('とても長いフォルダの名前をつけてみたときの表示を確かめる');
      await repo.saveMemo(title: 'とても長いタイトル' * 8, body: '本文がとても長い場合の表示。' * 20);
    });
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(MemoCard), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.memo_new_folder));
    await settle(tester);
    expect(tester.takeException(), isNull);
  });
}
