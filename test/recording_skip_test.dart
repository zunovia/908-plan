// After a take the four steps (breathing dot, mini insight, self assessment,
// quiet word) can be skipped in one tap: home opens, the take stays saved
// (once), and the phase is reset for the next take.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zero_app/core/providers/audio_providers.dart';
import 'package:zero_app/core/providers/storage_providers.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/features/home/providers/home_provider.dart';
import 'package:zero_app/features/recording/data/recording_model.dart';
import 'package:zero_app/features/recording/presentation/screens/recording_screen.dart';
import 'package:zero_app/features/recording/providers/recording_phase_provider.dart';
import 'package:zero_app/features/recording/providers/recording_provider.dart';

import 'fakes/recording_fakes.dart';

/// Stop saves through the repository (once) without file I/O.
class _SavingNotifier extends RecordingNotifier {
  @override
  Future<void> stopRecording() async {
    if (!state.isRecording || state.isStopping) return;
    state = state.copyWith(isStopping: true);
    await ref.read(localRecordingRepositoryProvider).saveRecording(
          RecordingModel(
            id: '1',
            recordedAt: DateTime(2026, 12, 2, 9),
            durationSeconds: 3,
            energy: 0.5,
            clarity: 0.5,
            expressionRange: 0.5,
            tempo: 3,
          ),
        );
    state = state.copyWith(isRecording: false, isStopping: false, filePath: 'x.wav', lastRecordingId: '1');
  }
}

class _QuietHome extends HomeNotifier {
  int refreshes = 0;

  @override
  HomeState build() => const HomeState();

  @override
  void refreshData() => refreshes++;
}

void main() {
  Future<(GoRouter, FakeRecordingRepository, FakeRecorderService, ProviderContainer, _QuietHome)> open(
    WidgetTester tester,
  ) async {
    final recorder = FakeRecorderService();
    final repo = FakeRecordingRepository();
    final home = _QuietHome();
    final c = ProviderContainer(overrides: [
      recorderServiceProvider.overrideWithValue(recorder),
      localRecordingRepositoryProvider.overrideWithValue(repo),
      voiceClipServiceProvider.overrideWithValue(FakeVoiceClipService()),
      recordingTempDirectoryProvider.overrideWithValue(() async => Directory('fake_tmp')),
      soundManagerProvider.overrideWithValue(FakeSoundManager()),
      recordingProvider.overrideWith(_SavingNotifier.new),
      homeProvider.overrideWith(() => home),
    ]);
    addTearDown(c.dispose);
    final router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(
        path: '/home',
        builder: (context, _) => Scaffold(
          body: TextButton(onPressed: () => context.push('/recording'), child: const Text('home')),
        ),
      ),
      GoRoute(path: '/recording', builder: (_, __) => const RecordingScreen(durationSeconds: 30)),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    await tester.pump();
    await tester.tap(find.text('home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byIcon(Icons.stop));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(c.read(recordingPhaseProvider), RecordingPhase.breathing);
    return (router, repo, recorder, c, home);
  }

  String top(GoRouter r) => r.routerDelegate.currentConfiguration.last.matchedLocation;

  for (final target in [
    RecordingPhase.breathing,
    RecordingPhase.miniInsight,
    RecordingPhase.selfAssessment,
    RecordingPhase.quietWord,
  ]) {
    testWidgets('skip at ${target.name}: one tap goes home, the take stays saved once', (tester) async {
      final (router, repo, recorder, c, home) = await open(tester);
      final notifier = c.read(recordingPhaseProvider.notifier);
      while (c.read(recordingPhaseProvider) != target) {
        notifier.nextPhase();
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(repo.saved, hasLength(1));

      // One skip control in every step.
      final skip = find.text('スキップ');
      expect(skip, findsOneWidget);
      await tester.tap(skip);
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(top(router), '/home');
      expect(find.byType(RecordingScreen), findsNothing);
      expect(c.read(recordingPhaseProvider), RecordingPhase.recording);
      expect(repo.saved, hasLength(1), reason: 'saved once, not again');
      expect(recorder.startedPaths, hasLength(1), reason: 'no new take started while leaving');
      expect(home.refreshes, 1);

      await tester.pumpWidget(const SizedBox());
      c.dispose();
      await tester.pump(const Duration(seconds: 4));
    });
  }

  testWidgets('double tap on skip leaves once', (tester) async {
    final (router, repo, _, c, home) = await open(tester);
    final skip = find.byKey(const ValueKey('recording-skip'));
    await tester.tap(skip);
    await tester.tap(skip, warnIfMissed: false);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(top(router), '/home');
    expect(home.refreshes, 1);
    expect(repo.saved, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    await tester.pump(const Duration(seconds: 4));
  });
}
