import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 動きの共通部品。
///
/// 動きを減らす判定は [reduceMotionOf] の 1 か所だけ（端末の「アニメーションを減らす」設定。
/// アプリ内に別の設定は無い）。ON なら全部の動きが即時（Duration.zero）になる。

/// 端末の「アニメーションを減らす」が ON か。
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// 画面切り替え・出現の標準の長さと曲線。
abstract final class Motion {
  static const Duration page = Duration(milliseconds: 260);
  static const Duration item = Duration(milliseconds: 320);
  static const Duration staggerStep = Duration(milliseconds: 50);
  static const Duration countUp = Duration(milliseconds: 700);
  static const Curve curve = Curves.easeOutCubic;
  static const double pageSlide = 14;
  static const double itemSlide = 8;

  /// 動きを減らすなら 0、そうでなければ [normal]。
  static Duration of(BuildContext context, Duration normal) =>
      reduceMotionOf(context) ? Duration.zero : normal;
}

/// フェード＋少し上へのスライドで出る画面（go_router の pageBuilder 用）。
CustomTransitionPage<T> motionPage<T>({
  required GoRouterState state,
  required Widget child,
  LocalKey? key,
}) {
  return CustomTransitionPage<T>(
    key: key ?? state.pageKey,
    name: state.name ?? state.path,
    arguments: <String, String>{...state.pathParameters, ...state.uri.queryParameters},
    restorationId: state.pageKey.value,
    child: child,
    transitionDuration: Motion.page,
    reverseTransitionDuration: Motion.page,
    transitionsBuilder: (context, animation, secondary, child) {
      if (reduceMotionOf(context)) return child;
      final curved = CurvedAnimation(parent: animation, curve: Motion.curve);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.016), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// タブ間の切り替え（ShellRoute 内）用。フェードだけを軽く。
CustomTransitionPage<T> motionTabPage<T>({
  required GoRouterState state,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: state.pageKey,
    name: state.name ?? state.path,
    child: child,
    transitionDuration: Motion.page,
    reverseTransitionDuration: Duration.zero,
    transitionsBuilder: (context, animation, secondary, child) {
      if (reduceMotionOf(context)) return child;
      final curved = CurvedAnimation(parent: animation, curve: Motion.curve);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.012), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// 子を [index] 番目としてずらして出す（フェード＋上へ 8px）。一度だけ再生する。
class StaggerIn extends StatefulWidget {
  const StaggerIn({super.key, required this.index, required this.child});

  /// 何番目か（0 始まり。1 つ進むごとに 50ms 遅れる）。
  final int index;
  final Widget child;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.item);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotionOf(context)) {
      _c.value = 1;
      return;
    }
    final delay = Motion.staggerStep * widget.index;
    if (delay == Duration.zero) {
      _c.forward();
    } else {
      Future<void>.delayed(delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _c, curve: Motion.curve);
    return AnimatedBuilder(
      animation: curved,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: curved.value,
        child: Transform.translate(offset: Offset(0, (1 - curved.value) * Motion.itemSlide), child: child),
      ),
    );
  }
}

/// 整数を 0 から数え上げて表示する。動きを減らすなら最初から最終値。
class CountUpText extends StatelessWidget {
  const CountUpText({
    super.key,
    required this.value,
    this.style,
    this.format,
    this.duration = Motion.countUp,
  });

  final int value;
  final TextStyle? style;

  /// 表示の整形（既定は数字のみ）。
  final String Function(int value)? format;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final d = reduceMotionOf(context) ? Duration.zero : duration;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: d,
      curve: Motion.curve,
      builder: (context, v, _) {
        final n = math.min(value, v.round());
        return Text(format == null ? '$n' : format!(n), style: style);
      },
    );
  }
}

/// 完了画面などの柔らかな広がり（円がふわっと広がって薄れる）。適用は各画面で。
class SoftBloom extends StatefulWidget {
  const SoftBloom({super.key, required this.color, this.size = 220, this.child});

  final Color color;
  final double size;
  final Widget? child;

  @override
  State<SoftBloom> createState() => _SoftBloomState();
}

class _SoftBloomState extends State<SoftBloom> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotionOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = Curves.easeOutCubic.transform(_c.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: widget.size * (0.55 + 0.45 * t),
                height: widget.size * (0.55 + 0.45 * t),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(alpha: 0.22 * (1 - 0.5 * t)),
                ),
              ),
              Container(
                width: widget.size * (0.35 + 0.25 * t),
                height: widget.size * (0.35 + 0.25 * t),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(alpha: 0.32),
                ),
              ),
              if (child != null) child,
            ],
          );
        },
        child: widget.child,
      ),
    );
  }
}
