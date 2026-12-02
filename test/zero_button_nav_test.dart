import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/shared/widgets/zero_bottom_nav.dart';
import 'package:zero_app/shared/widgets/zero_button.dart';

Widget _wrap(Widget child, {ThemeData? theme}) => MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('ZeroButton', () {
    testWidgets('primary: pill shape, calls onPressed, has Semantics label', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_wrap(
        ZeroButton(label: 'Go', playSound: false, onPressed: () => taps++),
      ));
      final material = tester.widget<Material>(
        find.descendant(of: find.byType(FilledButton), matching: find.byType(Material)).first,
      );
      expect(material.shape, isA<StadiumBorder>());
      await tester.tap(find.text('Go'));
      expect(taps, 1);
      expect(find.bySemanticsLabel('Go'), findsOneWidget);
    });

    testWidgets('secondary and text variants render their own button types', (tester) async {
      await tester.pumpWidget(_wrap(Column(children: [
        ZeroButton(label: 'B', playSound: false, onPressed: () {}, variant: ZeroButtonVariant.secondary),
        ZeroButton(label: 'C', playSound: false, onPressed: () {}, variant: ZeroButtonVariant.text),
      ])));
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.byType(TextButton), findsOneWidget);
    });

    testWidgets('disabled when onPressed is null', (tester) async {
      await tester.pumpWidget(_wrap(const ZeroButton(label: 'Off', onPressed: null)));
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    });

    testWidgets('full width by default, natural width when fullWidth is false', (tester) async {
      await tester.pumpWidget(_wrap(ZeroButton(label: 'W', playSound: false, onPressed: () {})));
      final full = tester.getSize(find.byType(FilledButton)).width;
      await tester.pumpWidget(
        _wrap(ZeroButton(label: 'W', playSound: false, fullWidth: false, onPressed: () {})),
      );
      final small = tester.getSize(find.byType(FilledButton)).width;
      expect(full, greaterThan(small));
    });

    testWidgets('works without a ProviderScope even when playSound is true', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_wrap(ZeroButton(label: 'S', onPressed: () => taps++)));
      await tester.tap(find.text('S'));
      expect(taps, 1);
    });
  });

  group('ZeroBottomNav', () {
    Future<void> pump(WidgetTester tester, String lang) async {
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          ShellRoute(
            builder: (_, __, child) => Scaffold(body: child, bottomNavigationBar: const ZeroBottomNav()),
            routes: [
              for (final p in ['/home', '/reports', '/history', '/release', '/settings'])
                GoRoute(path: p, builder: (_, __) => Text('page $p')),
            ],
          ),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.light,
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('uses a NavigationBar with 5 tabs: Home / Reports / Records / Let go / Settings', (tester) async {
      await pump(tester, 'ja');
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      for (final label in ['ホーム', 'レポート', '記録', '手放す', '設定']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('履歴'), findsNothing);
    });

    testWidgets('tapping a tab changes the route and selection', (tester) async {
      await pump(tester, 'ja');
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 0);
      await tester.tap(find.text('記録'));
      await tester.pumpAndSettle();
      expect(find.text('page /history'), findsOneWidget);
      expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex, 2);
    });

    testWidgets('history tab label in each language', (tester) async {
      for (final e in {'en': 'Journal', 'es': 'Diario', 'pt': 'Diário'}.entries) {
        await pump(tester, e.key);
        expect(find.text(e.value), findsOneWidget, reason: e.key);
      }
    });
  });
}
