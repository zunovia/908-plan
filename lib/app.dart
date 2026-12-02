import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'core/update/in_app_update_controller.dart';
import 'core/update/update_ready_bar.dart';
import 'core/providers/auth_provider.dart';
import 'core/notifications/notification_route.dart';
import 'features/settings/providers/settings_provider.dart';
import 'features/onboarding/providers/onboarding_provider.dart';
import 'features/onboarding/presentation/screens/splash_screen.dart';
import 'features/onboarding/presentation/screens/philosophy_screen.dart';
import 'features/onboarding/presentation/screens/metaphor_screen.dart';
import 'features/onboarding/presentation/screens/mechanism_screen.dart';
import 'features/onboarding/presentation/screens/mic_permission_screen.dart';
import 'features/onboarding/presentation/screens/notification_screen.dart';
import 'features/onboarding/presentation/screens/first_recording_screen.dart';
import 'features/home/presentation/screens/home_screen.dart';
import 'features/recording/presentation/screens/recording_screen.dart';
import 'features/reports/presentation/screens/reports_screen.dart';
import 'features/history/presentation/screens/history_screen.dart';
import 'features/notes/presentation/screens/memo_edit_screen.dart';
import 'features/settings/presentation/screens/settings_screen.dart';
import 'features/demo/presentation/screens/demo_screen.dart';
import 'features/demo/presentation/screens/demo_report_screen.dart';
import 'features/release/presentation/release_routes.dart';
import 'features/release/providers/release_providers.dart';
import 'shared/motion/motion.dart';
import 'shared/widgets/zero_bottom_nav.dart';

/// Tells the router to run `redirect` again (onboarding state changed).
class RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// The app's one GoRouter. It is built once and never rebuilt.
///
/// It used to `watch` auth and onboarding, so every sign-in created a new
/// GoRouter (back at '/'), which disposed the splash in the middle of its
/// startup work ("Cannot use ref after the widget was disposed"). Now an
/// onboarding change only re-runs `redirect` (via [RouterRefresh]), which
/// reads the current value.
///
/// Local-first: no route needs a Firebase user (all data stays on the
/// device; the anonymous sign-in runs in the background and may arrive
/// minutes later on networks that black-hole IPv6), so auth changes never
/// move the user anywhere.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = RouterRefresh();
  ref.listen(onboardingCompleteProvider, (_, __) => refresh.refresh());
  ref.onDispose(refresh.dispose);

  final rootNavigatorKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final isOnboardingDone = ref.read(onboardingCompleteProvider).valueOrNull ?? false;
      final currentPath = state.uri.path;

      // Splash handles its own logic; the demo is open to everyone.
      if (currentPath == '/' || currentPath.startsWith('/demo')) return null;

      // Onboarding not complete → onboarding
      if (!isOnboardingDone && !currentPath.startsWith('/onboarding')) {
        return '/onboarding/philosophy';
      }

      // 通知から開く場所（起動直後はスプラッシュが /home へ進むときに回す）。
      if (currentPath == '/home') {
        final pendingRoute = ref.read(notificationRouteProvider);
        if (pendingRoute != null && pendingRoute != '/home') {
          Future.microtask(
            () => ref.read(notificationRouteProvider.notifier).state = null,
          );
          return pendingRoute;
        }
      }

      return null;
    },
    routes: [
      // Splash
      GoRoute(
        path: '/',
        pageBuilder: (_, state) => motionPage(state: state, child: const SplashScreen()),
      ),

      // Onboarding
      GoRoute(
        path: '/onboarding/philosophy',
        pageBuilder: (_, state) => motionPage(state: state, child: const PhilosophyScreen()),
      ),
      GoRoute(
        path: '/onboarding/metaphor',
        pageBuilder: (_, state) => motionPage(state: state, child: const MetaphorScreen()),
      ),
      GoRoute(
        path: '/onboarding/mechanism',
        pageBuilder: (_, state) => motionPage(state: state, child: const MechanismScreen()),
      ),
      GoRoute(
        path: '/onboarding/mic-permission',
        pageBuilder: (_, state) => motionPage(state: state, child: const MicPermissionScreen()),
      ),
      GoRoute(
        path: '/onboarding/notification',
        pageBuilder: (_, state) => motionPage(state: state, child: const NotificationScreen()),
      ),
      GoRoute(
        path: '/onboarding/first-recording',
        pageBuilder: (_, state) => motionPage(state: state, child: const FirstRecordingScreen()),
      ),

      // Main (ShellRoute + BottomNav)
      ShellRoute(
        builder: (_, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (_, state) => motionTabPage(state: state, child: const HomeScreen()),
          ),
          GoRoute(
            path: '/reports',
            pageBuilder: (_, state) => motionTabPage(state: state, child: const ReportsScreen()),
          ),
          GoRoute(
            path: '/history',
            pageBuilder: (_, state) => motionTabPage(state: state, child: const HistoryScreen()),
            routes: [
              // メモの編集（全画面）。'memo/new' を ':id' より先に置く。
              GoRoute(
                path: 'memo/new',
                parentNavigatorKey: rootNavigatorKey,
                pageBuilder: (_, state) => motionPage(state: state, child: const MemoEditScreen()),
              ),
              GoRoute(
                path: 'memo/:id',
                parentNavigatorKey: rootNavigatorKey,
                pageBuilder: (_, state) =>
                    motionPage(state: state, child: MemoEditScreen(memoId: state.pathParameters['id'])),
              ),
            ],
          ),
          // 手放す（タブ + 全画面ルート。初回説明に同意するまでは説明へ）
          releaseTabRoute(
            rootNavigatorKey: rootNavigatorKey,
            isIntroAccepted: () => ref.read(releaseSettingsProvider).disclaimerAccepted,
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (_, state) => motionTabPage(state: state, child: const SettingsScreen()),
          ),
        ],
      ),

      // Monthly report (fullscreen; the same screen as /reports opened on the month)
      GoRoute(
        path: '/reports/monthly',
        pageBuilder: (_, state) =>
            motionPage(state: state, child: const ReportsScreen(initialPeriod: ReportPeriod.month)),
      ),

      // Recording (fullscreen)
      GoRoute(
        path: '/recording',
        pageBuilder: (_, state) {
          final durationStr = state.uri.queryParameters['duration'];
          final duration = int.tryParse(durationStr ?? '') ?? 30;
          return motionPage(state: state, child: RecordingScreen(durationSeconds: duration));
        },
      ),

      // Demo
      GoRoute(
        path: '/demo',
        pageBuilder: (_, state) => motionPage(state: state, child: const DemoScreen()),
      ),
      GoRoute(
        path: '/demo/report',
        pageBuilder: (_, state) => motionPage(state: state, child: const DemoReportScreen()),
      ),
    ],
  );
});

class ZeroApp extends ConsumerStatefulWidget {
  const ZeroApp({super.key});

  @override
  ConsumerState<ZeroApp> createState() => _ZeroAppState();
}

class _ZeroAppState extends ConsumerState<ZeroApp> {
  late final AppLifecycleListener _lifecycle;
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    // Still no Firebase user (offline / slow network at the first start):
    // try again in the background each time the app comes back. Never
    // blocks the UI; the splash starts the first attempt.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.read(backgroundSignInProvider).ensureSignedIn();
        ref.read(inAppUpdateProvider).recheckDownloaded();
      },
    );
    // 新しい版があれば Play の確認画面を出す（起動の画面が落ち着いてから）。
    _updateTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) ref.read(inAppUpdateProvider).start();
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    // 通知のタップ: 開く場所へ移ってから null に戻す。スプラッシュ・オンボーディング中は
    // そのまま残し、/home に進むときに routerProvider の redirect が回す。
    ref.listen<String?>(notificationRouteProvider, (_, route) {
      if (route == null) return;
      final path = router.routerDelegate.currentConfiguration.uri.path;
      if (path == '/' || path.startsWith('/onboarding')) return;
      router.go(route);
      Future.microtask(
        () => ref.read(notificationRouteProvider.notifier).state = null,
      );
    });
    final themeMode = ref.watch(
      settingsProvider.select((s) => s.themeMode),
    );
    final localeCode = ref.watch(
      settingsProvider.select((s) => s.localeCode),
    );

    return MaterialApp.router(
      title: 'Voxna',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: localeCode == 'system' ? null : Locale(localeCode),
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: switch (themeMode) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        _ => ThemeMode.system,
      },
      routerConfig: router,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarsStyleFor(Theme.of(context)),
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}

/// 上の時計・電池と下の操作ボタンの色を、明るい／暗いテーマに合わせる。
///
/// AppBar の無い画面では誰も指定しないため、暗いテーマでも黒い文字のままに
/// なり、背景に溶けて読めなかった（1.3.0 の実機で確認）。
SystemUiOverlayStyle systemBarsStyleFor(ThemeData theme) {
  final dark = theme.brightness == Brightness.dark;
  final navColor = theme.navigationBarTheme.backgroundColor ?? theme.colorScheme.surface;
  return (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: navColor,
    systemNavigationBarDividerColor: navColor,
    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
  );
}

class MainShell extends StatelessWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // 「再起動して更新」の帯は、下のタブのある画面にだけ出す（書いている途中の
    // 画面やダイアログの主ボタンに重ねないため）。
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(child: child),
          const Positioned(left: 0, right: 0, bottom: 0, child: UpdateReadyBar()),
        ],
      ),
      bottomNavigationBar: const ZeroBottomNav(),
    );
  }
}
