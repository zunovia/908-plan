import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/sound_manager.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/providers/audio_providers.dart';

/// ボタンの種類。
enum ZeroButtonVariant {
  /// 主ボタン（塗りつぶし）。
  primary,

  /// 副ボタン（枠だけ）。
  secondary,

  /// 文字だけ。
  text,
}

/// Voxna の共通ボタン（ピル型）。
///
/// [onPressed] が null なら押せない状態（見た目は Material の無効色）。
/// [fullWidth] なら横幅いっぱい。[playSound] が true なら押したときにクリック音を鳴らす
/// （ProviderScope が無い場所では鳴らさない）。
class ZeroButton extends StatelessWidget {
  const ZeroButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ZeroButtonVariant.primary,
    this.fullWidth = true,
    this.height = AppSpacing.buttonHeight,
    this.playSound = true,
    this.icon,
    this.semanticsLabel,
  });

  /// ボタンの文言。
  final String label;

  /// 押したとき。null なら無効。
  final VoidCallback? onPressed;

  /// 見た目の種類。
  final ZeroButtonVariant variant;

  /// 横幅いっぱいにするか。
  final bool fullWidth;

  /// ボタンの高さ。
  final double height;

  /// クリック音を鳴らすか。
  final bool playSound;

  /// 文言の前のアイコン（任意）。
  final IconData? icon;

  /// 読み上げ用の文言（無ければ [label]）。
  final String? semanticsLabel;

  VoidCallback? _handler(BuildContext context) {
    final cb = onPressed;
    if (cb == null) return null;
    if (!playSound) return cb;
    return () {
      try {
        final container = ProviderScope.containerOf(context, listen: false);
        container.read(soundManagerProvider).play(SoundId.click);
      } catch (_) {
        // 音が鳴らせなくても操作は続ける。
      }
      cb();
    };
  }

  @override
  Widget build(BuildContext context) {
    final handler = _handler(context);
    final fontSize = height >= 60 ? 19.0 : 15.0;
    final style = TextStyle(fontSize: fontSize, fontWeight: FontWeight.w700);
    final child = icon == null
        ? Text(label, style: style, textAlign: TextAlign.center)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: Text(label, style: style)),
            ],
          );
    final size = Size(fullWidth ? double.infinity : 64, height);

    final Widget button = switch (variant) {
      ZeroButtonVariant.primary => FilledButton(
          onPressed: handler,
          style: FilledButton.styleFrom(minimumSize: size),
          child: child,
        ),
      ZeroButtonVariant.secondary => OutlinedButton(
          onPressed: handler,
          style: OutlinedButton.styleFrom(minimumSize: size),
          child: child,
        ),
      ZeroButtonVariant.text => TextButton(
          onPressed: handler,
          style: TextButton.styleFrom(minimumSize: Size(size.width, height < 48 ? 48 : height)),
          child: child,
        ),
    };

    return Semantics(
      button: true,
      enabled: handler != null,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      child: fullWidth ? SizedBox(width: double.infinity, child: button) : button,
    );
  }
}
