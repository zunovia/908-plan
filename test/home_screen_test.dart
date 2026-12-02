import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/features/home/presentation/screens/home_screen.dart';
import 'package:zero_app/features/home/providers/home_provider.dart';

class _Home extends HomeNotifier {
  _Home(this._s);
  final HomeState _s;
  @override
  HomeState build() => _s;
}

void main() {
  Future<AppLocalizations> pump(WidgetTester tester, String lang, {int streak = 5, ThemeData? theme}) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [homeProvider.overrideWith(() => _Home(HomeState(streak: streak)))],
      child: MediaQuery(
        data: const MediaQueryData(disableAnimations: true, size: Size(411, 914)),
        child: MaterialApp(
          theme: theme ?? AppTheme.light,
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const HomeScreen(),
        ),
      ),
    ));
    await tester.pump();
    return lookupAppLocalizations(Locale(lang));
  }

  for (final lang in ['ja', 'en', 'es', 'pt']) {
    testWidgets('$lang: record button has a visible label and the same Semantics label', (tester) async {
      final l10n = await pump(tester, lang);
      expect(find.text(l10n.home_record_label), findsOneWidget);
      expect(find.bySemanticsLabel(l10n.home_record_label), findsWidgets);
      expect(find.text(l10n.home_prompt_eyebrow), findsOneWidget);
    });
  }

  testWidgets('shows the streak pill, or the start message at 0 days', (tester) async {
    var l10n = await pump(tester, 'ja', streak: 5);
    expect(find.text(l10n.home_streak_short(5)), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    l10n = await pump(tester, 'ja', streak: 0);
    expect(find.text(l10n.home_start_today), findsOneWidget);
  });

  testWidgets('dark theme renders without errors', (tester) async {
    await pump(tester, 'ja', theme: AppTheme.dark);
    expect(tester.takeException(), isNull);
  });

  test('greeting changes with the time of day', () {
    final l10n = lookupAppLocalizations(const Locale('ja'));
    expect(homeGreeting(l10n, DateTime(2026, 12, 2, 8)), l10n.home_greeting_morning);
    expect(homeGreeting(l10n, DateTime(2026, 12, 2, 13)), l10n.home_greeting_afternoon);
    expect(homeGreeting(l10n, DateTime(2026, 12, 2, 19)), l10n.home_greeting_evening);
    expect(homeGreeting(l10n, DateTime(2026, 12, 2, 2)), l10n.home_greeting_night);
  });

  for (final size in [const Size(411, 914), const Size(360, 640)]) {
    testWidgets(
        'record button is visible above the tab bar without scrolling (${size.width.toInt()}x${size.height.toInt()})',
        (tester) async {
      tester.view.physicalSize = size * 2.625;
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      const navHeight = 104.0; // NavigationBar 84 + gesture bar
      await tester.pumpWidget(ProviderScope(
        overrides: [homeProvider.overrideWith(() => _Home(const HomeState(streak: 0)))],
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: HomeScreen(),
            bottomNavigationBar: SizedBox(height: navHeight),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final l10n = lookupAppLocalizations(const Locale('ja'));
      final label = tester.getRect(find.text(l10n.home_record_label));
      expect(label.bottom, lessThanOrEqualTo(size.height - navHeight));
      final button = tester.getRect(find.bySemanticsLabel(l10n.home_record_label).first);
      expect(button.bottom, lessThanOrEqualTo(size.height - navHeight));
      expect(tester.takeException(), isNull);
    });
  }

  // 横向き・小さい画面・大きい文字・「再起動して更新」の帯（56dp）ありでも、はみ出さない。
  for (final size in [const Size(640, 360), const Size(914, 411), const Size(320, 480), const Size(360, 640)]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final lang in ['ja', 'es']) {
        testWidgets('no overflow: ${size.width.toInt()}x${size.height.toInt()} x$scale $lang with update bar',
            (tester) async {
          tester.view.physicalSize = size * 2.625;
          tester.view.devicePixelRatio = 2.625;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(ProviderScope(
            overrides: [homeProvider.overrideWith(() => _Home(const HomeState(streak: 3)))],
            child: MaterialApp(
              theme: AppTheme.light,
              locale: Locale(lang),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const Scaffold(
                body: HomeScreen(),
                bottomNavigationBar: SizedBox(height: 104.0 + 56.0),
              ),
            ),
          ));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
