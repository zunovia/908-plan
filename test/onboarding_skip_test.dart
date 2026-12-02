// The explanation screens (philosophy / metaphor / mechanism) can be skipped
// straight to the next required step (the microphone permission screen).
// Nothing else is skipped: onboarding is not marked complete.

import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/app.dart';
import 'package:zero_app/features/onboarding/presentation/screens/mic_permission_screen.dart';
import 'package:zero_app/features/onboarding/providers/onboarding_provider.dart';

class _NotDone extends OnboardingNotifier {
  int completes = 0;

  @override
  Future<bool> build() async => false;

  @override
  Future<void> complete() async {
    completes++;
    state = const AsyncData(true);
  }
}

void main() {
  for (final start in [
    '/onboarding/philosophy',
    '/onboarding/metaphor',
    '/onboarding/mechanism',
  ]) {
    testWidgets('skip on $start goes to the microphone permission screen', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final notDone = _NotDone();
      final c = ProviderContainer(overrides: [
        onboardingCompleteProvider.overrideWith(() => notDone),
      ]);
      addTearDown(c.dispose);
      final router = c.read(routerProvider);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ));
      await c.read(onboardingCompleteProvider.future);
      router.go(start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final skip = find.byKey(const ValueKey('onboarding-skip'));
      expect(skip, findsOneWidget);
      expect(find.text('スキップ'), findsOneWidget);
      await tester.tap(skip);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(router.routerDelegate.currentConfiguration.uri.path, '/onboarding/mic-permission');
      expect(find.byType(MicPermissionScreen), findsOneWidget);
      // Only the explanation was skipped: onboarding is still not complete.
      expect(notDone.completes, 0);
      expect(c.read(onboardingCompleteProvider).valueOrNull, isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
