import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:zero_app/app.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/core/update/in_app_update_controller.dart';
import 'package:zero_app/core/update/update_policy.dart';
import 'package:zero_app/core/update/update_ready_bar.dart';

AppUpdateInfo info({
  UpdateAvailability availability = UpdateAvailability.updateAvailable,
  bool flexible = true,
  int? code = 19,
  InstallStatus status = InstallStatus.unknown,
}) =>
    AppUpdateInfo(
      updateAvailability: availability,
      immediateUpdateAllowed: true,
      immediateAllowedPreconditions: null,
      flexibleUpdateAllowed: flexible,
      flexibleAllowedPreconditions: null,
      availableVersionCode: code,
      installStatus: status,
      packageName: 'app.voxna.android',
      clientVersionStalenessDays: null,
      updatePriority: 0,
    );

class FakeGateway implements UpdateGateway {
  FakeGateway(this.info, {this.result = AppUpdateResult.userDeniedUpdate, this.throwOnCheck = false});
  AppUpdateInfo info;
  AppUpdateResult result;
  bool throwOnCheck;
  int starts = 0;
  int checks = 0;
  int completes = 0;
  final controller = StreamController<InstallStatus>.broadcast();

  @override
  Future<AppUpdateInfo> check() async {
    checks++;
    if (throwOnCheck) throw PlatformException(code: 'ERROR_API_NOT_AVAILABLE');
    return info;
  }

  @override
  Future<AppUpdateResult> startFlexible() async {
    starts++;
    return result;
  }

  @override
  Future<void> complete() async => completes++;

  @override
  Stream<InstallStatus> get statuses => controller.stream;
}

class MemoryStore implements UpdateAskStore {
  int? code;
  DateTime? at;
  int writes = 0;

  @override
  Future<({int? versionCode, DateTime? at})> read() async => (versionCode: code, at: at);

  @override
  Future<void> write(int versionCode, DateTime at) async {
    writes++;
    code = versionCode;
    this.at = at;
  }
}

void main() {
  final now = DateTime(2026, 12, 2, 12);

  group('UpdatePolicy', () {
    const policy = UpdatePolicy();
    test('まだ勧めていなければ勧める', () {
      expect(
          policy.shouldAsk(availableVersionCode: 19, lastAskedVersionCode: null, lastAskedAt: null, now: now), isTrue);
    });
    test('別の版なら、すぐ勧める', () {
      expect(policy.shouldAsk(availableVersionCode: 20, lastAskedVersionCode: 19, lastAskedAt: now, now: now), isTrue);
    });
    test('同じ版は 3 日あけるまで勧めない', () {
      final at = now.subtract(const Duration(days: 2, hours: 23));
      expect(policy.shouldAsk(availableVersionCode: 19, lastAskedVersionCode: 19, lastAskedAt: at, now: now), isFalse);
    });
    test('同じ版でも 3 日たてば、もう一度勧める', () {
      final at = now.subtract(const Duration(days: 3));
      expect(policy.shouldAsk(availableVersionCode: 19, lastAskedVersionCode: 19, lastAskedAt: at, now: now), isTrue);
    });
  });

  group('InAppUpdateController', () {
    InAppUpdateController make(FakeGateway g, MemoryStore s, {bool enabled = true}) =>
        InAppUpdateController(gateway: g, store: s, enabled: enabled, clock: () => now);

    test('新しい版があれば確認画面を出し、断られても記録する', () async {
      final g = FakeGateway(info());
      final s = MemoryStore();
      await make(g, s).start();
      expect(g.starts, 1);
      expect(s.code, 19);
      expect(s.at, now);
    });

    test('確認画面を出せなかったときは記録しない', () async {
      final g = FakeGateway(info(), result: AppUpdateResult.inAppUpdateFailed);
      final s = MemoryStore();
      await make(g, s).start();
      expect(g.starts, 1);
      expect(s.writes, 0);
    });

    test('受けてダウンロードが終わったら帯を出す', () async {
      final g = FakeGateway(info(), result: AppUpdateResult.success);
      final c = make(g, MemoryStore());
      await c.start();
      expect(c.ready, isTrue);
      expect(c.showBar, isTrue);
    });

    test('同じ版を最近勧めていれば、確認画面を出さない', () async {
      final g = FakeGateway(info());
      final s = MemoryStore()
        ..code = 19
        ..at = now.subtract(const Duration(days: 1));
      await make(g, s).start();
      expect(g.starts, 0);
    });

    test('新しい版がない・フレキシブル不可なら何もしない', () async {
      for (final i in [
        info(availability: UpdateAvailability.updateNotAvailable),
        info(flexible: false),
        info(code: null),
        info(availability: UpdateAvailability.developerTriggeredUpdateInProgress),
      ]) {
        final g = FakeGateway(i);
        await make(g, MemoryStore()).start();
        expect(g.starts, 0);
      }
    });

    test('前回のダウンロードが終わっていれば、すぐ帯を出す', () async {
      final g = FakeGateway(info(status: InstallStatus.downloaded));
      final c = make(g, MemoryStore());
      await c.start();
      expect(c.showBar, isTrue);
      expect(g.starts, 0);
    });

    test('ダウンロード完了の知らせで帯を出し、「あとで」で隠す', () async {
      final g = FakeGateway(info(availability: UpdateAvailability.updateNotAvailable));
      final c = make(g, MemoryStore());
      await c.start();
      expect(c.showBar, isFalse);
      g.controller.add(InstallStatus.downloading);
      g.controller.add(InstallStatus.downloaded);
      await Future<void>.delayed(Duration.zero);
      expect(c.showBar, isTrue);
      c.later();
      expect(c.showBar, isFalse);
      expect(c.ready, isTrue);
    });

    test('Play に聞けない端末（手元ビルドなど）でも落ちない', () async {
      final g = FakeGateway(info(), throwOnCheck: true);
      final c = make(g, MemoryStore());
      await c.start();
      await c.recheckDownloaded();
      expect(c.showBar, isFalse);
    });

    test('無効（開発版・Android 以外）なら Play に聞かない', () async {
      final g = FakeGateway(info());
      await make(g, MemoryStore(), enabled: false).start();
      expect(g.starts, 0);
    });

    test('start は一度だけ動く', () async {
      final g = FakeGateway(info());
      final c = make(g, MemoryStore());
      await c.start();
      await c.start();
      expect(g.starts, 1);
    });

    test('ダウンロード中でなければ、戻るたびに Play に聞き直さない', () async {
      final g = FakeGateway(info(availability: UpdateAvailability.updateNotAvailable));
      final c = make(g, MemoryStore());
      await c.start();
      await c.recheckDownloaded();
      await c.recheckDownloaded();
      expect(g.checks, 1);
    });

    test('断られたら、戻っても聞き直さない', () async {
      final g = FakeGateway(info());
      final c = make(g, MemoryStore());
      await c.start();
      await c.recheckDownloaded();
      expect(g.checks, 1);
    });

    test('アプリに戻ったときに、終わっていたダウンロードを拾う', () async {
      final g = FakeGateway(info(availability: UpdateAvailability.developerTriggeredUpdateInProgress));
      final c = make(g, MemoryStore());
      await c.start();
      g.info = info(status: InstallStatus.downloaded);
      await c.recheckDownloaded();
      expect(c.showBar, isTrue);
    });
  });

  group('UpdateReadyBar', () {
    Future<(FakeGateway, InAppUpdateController)> pump(WidgetTester tester, Locale locale,
        {double textScale = 1}) async {
      final g = FakeGateway(info(status: InstallStatus.downloaded));
      final c = InAppUpdateController(gateway: g, store: MemoryStore(), enabled: true, clock: () => now);
      await tester.pumpWidget(ProviderScope(
        overrides: [inAppUpdateProvider.overrideWith((ref) => c)],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: const Scaffold(body: Align(alignment: Alignment.bottomCenter, child: UpdateReadyBar())),
        ),
      ));
      expect(find.byKey(const ValueKey('update-ready-bar')), findsNothing);
      await c.start();
      await tester.pump();
      return (g, c);
    }

    testWidgets('準備ができたら帯を出し、「再起動して更新」で入れ替える', (tester) async {
      final (g, _) = await pump(tester, const Locale('ja'));
      expect(find.text('新しい版の準備ができました。'), findsOneWidget);
      await tester.tap(find.text('再起動して更新'));
      await tester.pump();
      expect(g.completes, 1);
    });

    testWidgets('「あとで」で帯を隠す', (tester) async {
      await pump(tester, const Locale('en'));
      expect(find.text('A new version is ready.'), findsOneWidget);
      await tester.tap(find.text('Later'));
      await tester.pump();
      expect(find.byKey(const ValueKey('update-ready-bar')), findsNothing);
    });

    testWidgets('es の文言もある', (tester) async {
      await pump(tester, const Locale('es'));
      expect(find.text('Reiniciar para actualizar'), findsOneWidget);
    });

    testWidgets('pt の文言もある', (tester) async {
      await pump(tester, const Locale('pt'));
      expect(find.text('Reiniciar para atualizar'), findsOneWidget);
    });

    testWidgets('文字を 2 倍にしても、はみ出さない（es）', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await pump(tester, const Locale('es'), textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.text('Reiniciar para actualizar'), findsOneWidget);
    });
  });

  group('MainShell と帯', () {
    testWidgets('帯はタブのすぐ上に出て、画面の FAB と SnackBar を覆わない', (tester) async {
      final g = FakeGateway(info(status: InstallStatus.downloaded));
      final c = InAppUpdateController(gateway: g, store: MemoryStore(), enabled: true, clock: () => now);
      final router = GoRouter(
        initialLocation: '/history',
        routes: [
          ShellRoute(
            builder: (_, __, child) => MainShell(child: child),
            routes: [
              for (final p in ['/home', '/reports', '/release', '/settings'])
                GoRoute(path: p, builder: (_, __) => Text('page $p')),
              GoRoute(
                path: '/history',
                builder: (_, __) => Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () => ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('snack'), duration: Duration(seconds: 30))),
                      child: const Text('show'),
                    ),
                  ),
                  floatingActionButton: FloatingActionButton.extended(
                    onPressed: () {},
                    label: const Text('fab'),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(ProviderScope(
        overrides: [inAppUpdateProvider.overrideWith((ref) => c)],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light,
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ));
      await tester.pumpAndSettle();
      await c.start();
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byKey(const ValueKey('update-ready-bar')));
      final nav = tester.getRect(find.byType(NavigationBar));
      expect(bar.bottom, lessThanOrEqualTo(nav.top));
      final fab = tester.getRect(find.byType(FloatingActionButton));
      expect(fab.overlaps(bar), isFalse);
      await tester.tap(find.text('show'));
      await tester.pumpAndSettle();
      final snack = tester.getRect(find.byType(SnackBar));
      expect(snack.overlaps(bar), isFalse);
      // 帯の「あとで」で、画面が元の高さに戻る。
      await tester.tap(find.text('あとで'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('update-ready-bar')), findsNothing);
    });
  });
}
