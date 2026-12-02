import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/features/release/data/content_repository.dart';
import 'package:zero_app/features/release/domain/models.dart';
import 'package:zero_app/features/release/presentation/release_ui.dart';
import 'package:zero_app/features/release/presentation/screens/chat_screen.dart';
import 'package:zero_app/features/release/presentation/screens/feelings_screen.dart';
import 'package:zero_app/features/release/presentation/screens/release_home_screen.dart';
import 'package:zero_app/features/release/presentation/screens/release_scene_screen.dart';
import 'package:zero_app/features/release/presentation/screens/write_screen.dart';
import 'package:zero_app/features/release/providers/release_providers.dart';

import '../release_test_helpers.dart';
import 'release_widget_harness.dart';

double _lum(Color c) {
  double f(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double _contrast(Color a, Color b) {
  final la = _lum(a);
  final lb = _lum(b);
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('ja'));

  setUpAll(ReleaseHarness.open);
  tearDownAll(ReleaseHarness.close);
  setUp(ReleaseHarness.reset);

  group('wheel content', () {
    test('ja and en have a wheel; es and pt fall back to en', () async {
      final repo = ContentRepository(const FileContentLoader());
      final ja = await repo.wheel(AppLang.ja);
      final en = await repo.wheel(AppLang.en);
      expect(ja!.core, hasLength(7));
      expect(ja.core.first.label, '悲しい');
      expect(en!.core.first.label, 'Sad');
      for (final lang in [AppLang.es, AppLang.pt]) {
        final w = await repo.wheel(lang);
        expect(w!.core.first.label, 'Sad', reason: lang.name);
      }
    });

    test('quotes: ja and en exist, es and pt fall back to en', () async {
      final repo = ContentRepository(const FileContentLoader());
      final en = await repo.quotes(AppLang.en);
      expect(en, isNotEmpty);
      expect((await repo.quotes(AppLang.es)).first.id, en.first.id);
      expect((await repo.quotes(AppLang.pt)).first.id, en.first.id);
      expect((await repo.quotes(AppLang.ja)).first.text, isNot(en.first.text));
    });
  });

  group('feelings screen', () {
    testWidgets('release: the chosen word goes to write as a selected chip, with its emotion', (tester) async {
      await ReleaseHarness.saveSettings();
      final c = ReleaseHarness.container();
      addTearDown(c.dispose);
      await ReleaseHarness.pump(tester, c, initialLocation: ReleasePaths.feelings);
      expect(find.byType(FeelingsScreen), findsOneWidget);

      // Nothing chosen yet: the two actions are disabled.
      FilledButton releaseButton() => tester.widget<FilledButton>(find.ancestor(
          of: find.text(l10n.rel_vx_feel_release), matching: find.byType(FilledButton)));
      expect(releaseButton().onPressed, isNull);

      await tester.tap(find.text('悲しい'));
      await ReleaseHarness.settle(tester);
      await tester.tap(find.text('傷ついた'));
      await ReleaseHarness.settle(tester);
      expect(releaseButton().onPressed, isNotNull);

      await tester.tap(find.text(l10n.rel_vx_feel_release));
      await ReleaseHarness.settle(tester);
      expect(find.byType(WriteScreen), findsOneWidget);
      final write = tester.widget<WriteScreen>(find.byType(WriteScreen));
      expect(write.feeling!.label, '傷ついた');
      expect(write.feeling!.emotion, EmotionTag.SADNESS);
      final chip = tester.widget<FilterChip>(find.widgetWithText(FilterChip, '傷ついた'));
      expect(chip.selected, isTrue);
      // The draft alone is enough to start (the main button is enabled).
      final start = tester.widget<FilledButton>(find.ancestor(
          of: find.text(l10n.rel_write_letgo), matching: find.byType(FilledButton)));
      expect(start.onPressed, isNotNull);
    });

    testWidgets('core only (no close word): the core name is the draft', (tester) async {
      await ReleaseHarness.saveSettings();
      final c = ReleaseHarness.container();
      addTearDown(c.dispose);
      await ReleaseHarness.pump(tester, c, initialLocation: ReleasePaths.feelings);
      await tester.tap(find.text('疲れた'));
      await ReleaseHarness.settle(tester);
      await tester.tap(find.text(l10n.rel_vx_feel_release));
      await ReleaseHarness.settle(tester);
      final write = tester.widget<WriteScreen>(find.byType(WriteScreen));
      expect(write.feeling!.label, '疲れた');
      expect(write.feeling!.emotion, EmotionTag.FATIGUE);
    });

    testWidgets('talk: the word is put in the chat input and not sent', (tester) async {
      await ReleaseHarness.saveSettings();
      final c = ReleaseHarness.container();
      addTearDown(c.dispose);
      await ReleaseHarness.pump(tester, c, initialLocation: ReleasePaths.feelings);
      await tester.tap(find.text('不安'));
      await ReleaseHarness.settle(tester);
      await tester.tap(find.text('焦り'));
      await ReleaseHarness.settle(tester);
      await tester.tap(find.text(l10n.rel_vx_feel_talk));
      await ReleaseHarness.settle(tester);
      expect(find.byType(ChatScreen), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, '焦り');
      // Nothing was sent: no user bubble, no turn saved.
      expect(c.read(dialogueRepositoryProvider).turns(), isEmpty);
    });
  });

  group('release home', () {
    testWidgets('shows the quick card first and four entry tiles that open their screens', (tester) async {
      await ReleaseHarness.saveSettings();
      final c = ReleaseHarness.container();
      addTearDown(c.dispose);
      await ReleaseHarness.pump(tester, c, initialLocation: '/release');
      expect(find.byType(ReleaseHomeScreen), findsOneWidget);
      for (final t in [
        l10n.rel_vx_quick_eyebrow,
        l10n.rel_vx_tile_feelings,
        l10n.rel_vx_tile_write,
        l10n.rel_vx_tile_talk,
        l10n.rel_breath_title,
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      // The quick card is above the tiles.
      expect(tester.getTopLeft(find.text(l10n.rel_vx_quick_eyebrow)).dy,
          lessThan(tester.getTopLeft(find.text(l10n.rel_vx_tile_feelings)).dy));

      await tester.tap(find.text(l10n.rel_vx_quick_go));
      await ReleaseHarness.settle(tester);
      expect(find.byType(ReleaseSceneScreen), findsOneWidget);
      expect(tester.widget<ReleaseSceneScreen>(find.byType(ReleaseSceneScreen)).args.quick, isTrue);
    });

    testWidgets('feelings tile opens the feelings screen', (tester) async {
      await ReleaseHarness.saveSettings();
      final c = ReleaseHarness.container();
      addTearDown(c.dispose);
      await ReleaseHarness.pump(tester, c, initialLocation: '/release');
      await tester.tap(find.text(l10n.rel_vx_tile_feelings));
      await ReleaseHarness.settle(tester);
      expect(find.byType(FeelingsScreen), findsOneWidget);
    });

    testWidgets('empty records show the soft card', (tester) async {
      await ReleaseHarness.saveSettings();
      final c = ReleaseHarness.container();
      addTearDown(c.dispose);
      await ReleaseHarness.pump(tester, c, initialLocation: '/release');
      await tester.scrollUntilVisible(find.text(l10n.rel_records_empty), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(l10n.rel_records_empty), findsOneWidget);
    });

    testWidgets('"let go later": snackbar with undo, double tap adds once, undo removes the new one', (tester) async {
      await ReleaseHarness.saveSettings();
      final c = ReleaseHarness.container();
      addTearDown(c.dispose);
      await ReleaseHarness.pump(tester, c, initialLocation: '/release');
      final repo = c.read(releaseRepositoryProvider);
      expect(repo.pendingEvents(), isEmpty);

      await tester.scrollUntilVisible(find.text(l10n.rel_vx_later_add), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(l10n.rel_vx_later_add));
      await tester.pump();
      await tester.tap(find.text(l10n.rel_vx_later_add), warnIfMissed: false);
      await ReleaseHarness.settle(tester);
      expect(repo.pendingEvents(), hasLength(1));
      expect(find.text(l10n.rel_vx_later_added), findsOneWidget);

      // A second tap within 2 minutes does not add another one (and does not offer undo).
      await tester.tap(find.text(l10n.rel_vx_later_add));
      await ReleaseHarness.settle(tester);
      expect(repo.pendingEvents(), hasLength(1));

      // The undo of the first snackbar was replaced; add after clearing and undo.
      await repo.deletePendingEvent(repo.pendingEvents().single.id);
      await ReleaseHarness.settle(tester);
      await tester.tap(find.text(l10n.rel_vx_later_add));
      await ReleaseHarness.settle(tester);
      expect(repo.pendingEvents(), hasLength(1));
      await tester.tap(find.text(l10n.rel_vx_later_undo));
      await ReleaseHarness.settle(tester);
      expect(repo.pendingEvents(), isEmpty);
    });

    test('quick card text keeps 4.5:1 on both gradient ends in light and dark', () {
      for (final s in [AppTheme.lightColorScheme, AppTheme.darkColorScheme]) {
        final end = Color.lerp(s.primary, s.onPrimary, 0.14)!;
        expect(_contrast(s.onPrimary, s.primary), greaterThanOrEqualTo(4.5), reason: '${s.brightness} start');
        expect(_contrast(s.onPrimary, end), greaterThanOrEqualTo(4.5), reason: '${s.brightness} end');
        // The pill button: secondary text on an onPrimary pill.
        expect(_contrast(s.secondary, s.onPrimary), greaterThanOrEqualTo(4.5), reason: '${s.brightness} button');
      }
    });
  });

  group('done screen quote', () {
    testWidgets('shows one quote with its source and remembers it', (tester) async {
      await ReleaseHarness.saveSettings();
      final c = ReleaseHarness.container();
      addTearDown(c.dispose);
      final repo = c.read(releaseRepositoryProvider);
      final id = await repo.startSession(kind: SessionKind.WORDS4);
      await repo.finishSession(id, 3);
      await ReleaseHarness.pump(tester, c, initialLocation: ReleasePaths.doneFor(id));
      expect(find.byKey(const ValueKey('done-quote')), findsOneWidget);
      final shown = tester.widget<Text>(find.byKey(const ValueKey('done-quote'))).data!;
      final quotes = await ContentRepository(const FileContentLoader()).quotes(AppLang.ja);
      final q = quotes.firstWhere((e) => e.text == shown);
      expect(c.read(releaseSettingsProvider).recentQuoteIds, [q.id]);
      expect(find.text(q.source), findsOneWidget);
    });
  });
}
