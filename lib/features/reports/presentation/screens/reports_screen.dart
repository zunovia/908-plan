import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/audio/sound_manager.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/providers/audio_providers.dart';
import '../../../../shared/motion/motion.dart';
import '../widgets/monthly_report_content.dart';
import '../widgets/weekly_report_content.dart';

/// レポートの期間。
enum ReportPeriod { week, month }

/// 選んでいる期間（タブを離れて戻っても保たれる）。
final reportPeriodProvider = StateProvider<ReportPeriod>((ref) => ReportPeriod.week);

/// レポートのタブ。上に題と「環境音」、その下に「週・月」の切り替え。
/// 環境音は自動では鳴らさない。ボタンを押したときだけ鳴らし、もう一度で止める。画面を離れたら止める。
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key, this.initialPeriod});

  /// 開くときの期間（無ければ前回の選択）。
  final ReportPeriod? initialPeriod;

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> with WidgetsBindingObserver {
  late final SoundManager _sound = ref.read(soundManagerProvider);
  GoRouter? _router;

  /// 表示は実際の再生状態から取る（別の経路で止まっても ON のまま残らない）。
  bool get _ambientOn => _sound.looping.value.contains(SoundId.ambientLoop);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sound.looping.addListener(_onLoopingChanged);
    final initial = widget.initialPeriod;
    if (initial != null) {
      Future.microtask(() {
        if (mounted) ref.read(reportPeriodProvider.notifier).state = initial;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final router = GoRouter.maybeOf(context);
    if (!identical(router, _router)) {
      _router?.routerDelegate.removeListener(_onRouteChanged);
      _router = router;
      _router?.routerDelegate.addListener(_onRouteChanged);
    }
  }

  void _onLoopingChanged() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  /// 上に別の画面が重なった（場所が /reports 以外になった）ら止める。
  void _onRouteChanged() {
    final router = _router;
    if (router == null || !_ambientOn) return;
    final path = router.routeInformationProvider.value.uri.path;
    if (path != '/reports' && !path.startsWith('/reports/')) _stopAmbient();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _stopAmbient();
    }
  }

  void _stopAmbient() {
    if (_ambientOn) _sound.stop(SoundId.ambientLoop);
  }

  @override
  void deactivate() {
    _stopAmbient();
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _sound.looping.removeListener(_onLoopingChanged);
    super.dispose();
  }

  void _toggleAmbient() {
    if (_ambientOn) {
      _sound.stop(SoundId.ambientLoop);
    } else {
      _sound.play(SoundId.ambientLoop, loop: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final period = ref.watch(reportPeriodProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg - 4, AppSpacing.md, AppSpacing.lg - 4, AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(l10n.nav_reports, style: AppTypography.display.copyWith(color: scheme.onSurface)),
                    ),
                  ),
                  _AmbientButton(label: l10n.report_ambient_sound, on: _ambientOn, onTap: _toggleAmbient),
                ],
              ),
              const SizedBox(height: 14),
              _PeriodTabs(
                label: l10n.report_period_label,
                weekLabel: l10n.report_period_week,
                monthLabel: l10n.report_period_month,
                period: period,
                onChanged: (p) => ref.read(reportPeriodProvider.notifier).state = p,
              ),
              const SizedBox(height: 14),
              AnimatedSwitcher(
                duration: Motion.of(context, Motion.item),
                child: period == ReportPeriod.week
                    ? const WeeklyReportContent(key: ValueKey('week'))
                    : const MonthlyReportContent(key: ValueKey('month')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 「環境音」のトグル（押したときだけ鳴る）。
class _AmbientButton extends StatelessWidget {
  const _AmbientButton({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = on ? scheme.onPrimaryContainer : scheme.onSurface;
    return Semantics(
      button: true,
      toggled: on,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: on ? scheme.primaryContainer : scheme.surfaceContainerLow,
        shape: StadiumBorder(side: BorderSide(color: scheme.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(on ? Icons.volume_up_outlined : Icons.volume_off_outlined, size: 18, color: fg),
                  const SizedBox(width: 6),
                  Text(label, style: AppTypography.caption.copyWith(color: fg, fontSize: 13)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 「週・月」のピル型切り替え。
class _PeriodTabs extends StatelessWidget {
  const _PeriodTabs({
    required this.label,
    required this.weekLabel,
    required this.monthLabel,
    required this.period,
    required this.onChanged,
  });

  final String label;
  final String weekLabel;
  final String monthLabel;
  final ReportPeriod period;
  final ValueChanged<ReportPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tab(ReportPeriod p, String text) {
      final selected = p == period;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: text,
          excludeSemantics: true,
          child: Material(
            color: selected ? scheme.surfaceContainerLow : Colors.transparent,
            shape: const StadiumBorder(),
            elevation: selected ? 1 : 0,
            shadowColor: scheme.shadow.withValues(alpha: 0.3),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onChanged(p),
              child: SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    text,
                    style: AppTypography.body.copyWith(
                      fontSize: 14,
                      color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      container: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(999)),
        child: Row(children: [tab(ReportPeriod.week, weekLabel), tab(ReportPeriod.month, monthLabel)]),
      ),
    );
  }
}
