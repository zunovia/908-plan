import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_typography.dart';

/// 説明の画面（考え方・たとえ・仕組み）の「スキップ」。説明を飛ばして、次に必要な手順
/// （マイクの許可の画面）へ進む。許可・通知・初回録音の画面は飛ばさない。
class OnboardingSkipButton extends StatelessWidget {
  const OnboardingSkipButton({super.key});

  /// 説明のあとの最初の手順。
  static const String nextPath = '/onboarding/mic-permission';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return TextButton(
      key: const ValueKey('onboarding-skip'),
      onPressed: () => context.go(nextPath),
      child: Text(
        l10n.common_skip,
        style: AppTypography.caption.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
