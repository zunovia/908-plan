import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zero_app/core/audio/sound_manager.dart';
import 'package:zero_app/core/providers/audio_providers.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/features/release/presentation/release_ui.dart';
import 'package:zero_app/features/release/presentation/screens/done_screen.dart';
import 'package:zero_app/features/release/domain/models.dart';
import 'package:zero_app/features/release/providers/release_providers.dart';
import 'package:zero_app/features/reports/data/report_model.dart';
import 'package:zero_app/features/reports/presentation/screens/reports_screen.dart';
import 'package:zero_app/features/reports/presentation/widgets/report_empty_card.dart';
import 'package:zero_app/features/reports/presentation/widgets/trend_line_chart.dart';
import 'package:zero_app/features/reports/presentation/widgets/weekly_voice_card.dart';
import 'package:zero_app/features/reports/providers/report_provider.dart';

import 'release/widgets/release_widget_harness.dart';

/// Records every play / stop.
class _RecordingSound implements SoundManager {
  final List<String> log = [];

  @override
  bool enabled = true;

  @override
  final ValueNotifier<Set<SoundId>> looping = ValueNotifier<Set<SoundId>>(const {});

  @override
  Future<void> play(SoundId sound, {bool loop = false}) async {
    log.add('play ${sound.name} loop=$loop');
    if (loop) looping.value = {...looping.value, sound};
  }

  @override
  Future<void> stop(SoundId sound) async {
    log.add('stop ${sound.name}');
    looping.value = {...looping.value}..remove(sound);
  }

  @override
  Future<void> stopAll() async {
    log.add('stopAll');
    looping.value = const {};
  }

  @override
  Future<void> dispose() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FixedReport extends ReportNotifier {
  _FixedReport(this.fixed);
  final ReportState fixed;

  @override
  ReportState build() => fixed;
}

class _FixedMonthly extends MonthlyReportNotifier {
  _FixedMonthly(this.fixed);
  final ReportState fixed;

  @override
  ReportState build() => fixed;
}

final _withData = ReportState(
  dateRange: '12/1 - 12/7',
  metrics: [DailyMetric(date: DateTime(2026, 12, 1), energy: 0.6, clarity: 0.6, expressionRange: 0.5)],
  highlight: 'H',
);
const _empty = ReportState();

void main() {
  final l10n = lookupAppLocalizations(const Locale('ja'));

  Future<(ProviderContainer, _RecordingSound)> pump(
    WidgetTester tester, {
    ReportState week = _empty,
    ReportState month = _empty,
    String initial = '/reports',
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final sound = _RecordingSound();
    final c = ProviderContainer(overrides: [
      soundManagerProvider.overrideWithValue(sound),
      reportProvider.overrideWith(() => _FixedReport(week)),
      monthlyReportProvider.overrideWith(() => _FixedMonthly(month)),
    ]);
    addTearDown(c.dispose);
    final router = GoRouter(initialLocation: initial, routes: [
      GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Text('HOME'))),
      GoRoute(path: '/reports', builder: (_, __) => const ReportsScreen()),
      GoRoute(
        path: '/reports/monthly',
        builder: (_, __) => const ReportsScreen(initialPeriod: ReportPeriod.month),
      ),
      GoRoute(path: '/recording', builder: (_, __) => const Scaffold(body: Text('RECORDING'))),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    return (c, sound);
  }

  testWidgets('opening the reports does not play any sound', (tester) async {
    final (_, sound) = await pump(tester, week: _withData);
    expect(sound.log, isEmpty);
    expect(find.text(l10n.report_ambient_sound), findsOneWidget);
  });

  testWidgets('the ambient button plays only when pressed, stops on the second press', (tester) async {
    final (_, sound) = await pump(tester, week: _withData);
    await tester.tap(find.text(l10n.report_ambient_sound));
    await tester.pump();
    expect(sound.log, ['play ambientLoop loop=true']);
    await tester.tap(find.text(l10n.report_ambient_sound));
    await tester.pump();
    expect(sound.log, ['play ambientLoop loop=true', 'stop ambientLoop']);
  });

  testWidgets('leaving the screen stops the sound; no stop is sent when it never played', (tester) async {
    final (c, sound) = await pump(tester, week: _withData);
    final router = GoRouter.of(tester.element(find.byType(ReportsScreen)));
    router.go('/home');
    await tester.pumpAndSettle();
    expect(sound.log, isEmpty);

    router.go('/reports');
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.report_ambient_sound));
    await tester.pump();
    router.go('/home');
    await tester.pumpAndSettle();
    expect(sound.log.last, 'stop ambientLoop');
    expect(c.read(soundManagerProvider), same(sound));
  });

  testWidgets('a screen pushed over the reports stops the ambient sound and the button reads OFF', (tester) async {
    final (_, sound) = await pump(tester, week: _withData);
    await tester.tap(find.text(l10n.report_ambient_sound));
    await tester.pump();
    expect(sound.looping.value, contains(SoundId.ambientLoop));
    final router = GoRouter.of(tester.element(find.byType(ReportsScreen)));
    router.push('/recording');
    await tester.pumpAndSettle();
    expect(sound.log.last, 'stop ambientLoop');
    router.pop();
    await tester.pumpAndSettle();
    expect(sound.looping.value, isEmpty);
    // 戻ってきても鳴らない。もう一度押すと鳴る。
    final before = sound.log.length;
    await tester.tap(find.text(l10n.report_ambient_sound));
    await tester.pump();
    expect(sound.log.length, before + 1);
    expect(sound.log.last, 'play ambientLoop loop=true');
  });

  testWidgets('going to the background stops the ambient sound', (tester) async {
    final (_, sound) = await pump(tester, week: _withData);
    await tester.tap(find.text(l10n.report_ambient_sound));
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(sound.log.last, 'stop ambientLoop');
    expect(sound.looping.value, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(sound.looping.value, isEmpty);
  });

  testWidgets('stopAll from elsewhere turns the button back OFF (one press plays again)', (tester) async {
    final (_, sound) = await pump(tester, week: _withData);
    await tester.tap(find.text(l10n.report_ambient_sound));
    await tester.pump();
    await sound.stopAll();
    await tester.pump();
    final plays = sound.log.where((e) => e.startsWith('play')).length;
    await tester.tap(find.text(l10n.report_ambient_sound));
    await tester.pump();
    // 表示が OFF なので 1 回の押下で再び鳴る（止める側には回らない）。
    expect(sound.log.where((e) => e.startsWith('play')).length, plays + 1);
  });

  testWidgets('week / month toggle switches in place and keeps the choice', (tester) async {
    final (c, _) = await pump(tester, week: _withData, month: _withData);
    expect(find.byKey(const ValueKey('weekly-content')), findsOneWidget);
    await tester.tap(find.text(l10n.report_period_month));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('monthly-content')), findsOneWidget);
    expect(c.read(reportPeriodProvider), ReportPeriod.month);
    await tester.tap(find.text(l10n.report_period_week));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const ValueKey('weekly-content')), findsOneWidget);
  });

  testWidgets('/reports/monthly opens the same screen on the month', (tester) async {
    await pump(tester, month: _withData, initial: '/reports/monthly');
    expect(find.byKey(const ValueKey('monthly-content')), findsOneWidget);
  });

  testWidgets('no recordings in the week: one empty card only, with a way to record', (tester) async {
    await pump(tester, week: _empty);
    expect(find.byType(ReportEmptyCard), findsOneWidget);
    expect(find.text(l10n.report_empty_title), findsOneWidget);
    expect(find.byType(TrendLineChart), findsNothing);
    expect(find.byType(WeeklyVoiceCard), findsNothing);
    await tester.tap(find.text(l10n.home_record_label));
    await tester.pump();
    await tester.pump();
    expect(find.text('RECORDING'), findsOneWidget);
  });

  testWidgets('no recordings in the month: the same empty card', (tester) async {
    await pump(tester, month: _empty);
    await tester.tap(find.text(l10n.report_period_month));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ReportEmptyCard), findsOneWidget);
    expect(find.byType(TrendLineChart), findsNothing);
  });

  testWidgets('week with data shows the cards, not the empty card', (tester) async {
    await pump(tester, week: _withData);
    expect(find.byType(ReportEmptyCard), findsNothing);
    expect(find.byType(TrendLineChart), findsOneWidget);
  });

  group('from the done screen', () {
    setUpAll(ReleaseHarness.open);
    tearDownAll(ReleaseHarness.close);
    setUp(ReleaseHarness.reset);

    testWidgets('"see the review" opens the reports and no ambient sound starts', (tester) async {
      await ReleaseHarness.saveSettings();
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final sound = _RecordingSound();
      final c = ReleaseHarness.container(extra: [
        soundManagerProvider.overrideWithValue(sound),
        reportProvider.overrideWith(() => _FixedReport(_withData)),
        monthlyReportProvider.overrideWith(() => _FixedMonthly(_withData)),
      ]);
      addTearDown(c.dispose);
      final repo = c.read(releaseRepositoryProvider);
      final id = await repo.startSession(kind: SessionKind.WORDS4);
      await repo.finishSession(id, 3);
      final router = GoRouter(initialLocation: ReleasePaths.doneFor(id), routes: [
        GoRoute(path: '/release', builder: (_, __) => const Scaffold(body: Text('RELEASE'))),
        GoRoute(path: '/release/done', builder: (_, s) => DoneScreen(sessionId: s.uri.queryParameters['session'] ?? '')),
        GoRoute(path: '/reports', builder: (_, __) => const ReportsScreen()),
      ]);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          theme: AppTheme.light,
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
        ),
      ));
      await ReleaseHarness.settle(tester);
      await tester.tap(find.text(l10n.rel_done_see_review));
      await ReleaseHarness.settle(tester);
      expect(find.byType(ReportsScreen), findsOneWidget);
      expect(sound.log, isEmpty);
    });
  });
}
