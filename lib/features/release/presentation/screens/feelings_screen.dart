import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../shared/motion/motion.dart';
import '../../../../shared/widgets/zero_button.dart';
import '../../domain/content_models.dart';
import '../../domain/models.dart';
import '../../providers/release_providers.dart';
import '../release_ui.dart';
import '../widgets/rel_app_bar.dart';

/// 「いまの気持ちから」（感情の輪）。核の気持ちを選び、任意で近い言葉を選んで、
/// 書く画面（手放す）か気持ちから話す画面へ、選んだ言葉を下書きとして渡す。
/// 感情の輪は ja / en のみ。es / pt は en の言葉を出す。
class FeelingsScreen extends ConsumerStatefulWidget {
  const FeelingsScreen({super.key});

  @override
  ConsumerState<FeelingsScreen> createState() => _FeelingsScreenState();
}

class _FeelingsScreenState extends ConsumerState<FeelingsScreen> {
  String? _coreId;
  String? _childId;

  /// 選んだ内容を下書きにする（近い言葉があればそれ、無ければ核の名前）。
  static ReleaseFeelingDraft draftFor(WheelCore core, WheelChild? child) => ReleaseFeelingDraft(
        label: child?.label ?? core.label,
        emotion: enumByName(EmotionTag.values, (child?.emotion.isNotEmpty ?? false) ? child!.emotion : core.emotion),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final wheel = ref.watch(releaseWheelProvider).valueOrNull;
    final cores = wheel?.core ?? const <WheelCore>[];
    final core = cores.where((c) => c.id == _coreId).firstOrNull;
    final child = core?.children.where((c) => c.id == _childId).firstOrNull;
    Color colorOf(WheelCore c) => AppColors.emotion(c.id, dark: dark, fallback: scheme.primary);

    return Scaffold(
      appBar: RelAppBar(title: l10n.rel_vx_tab_label),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ZeroButton(
                playSound: false,
                height: 54,
                label: l10n.rel_vx_feel_release,
                onPressed: core == null
                    ? null
                    : () => context.push(ReleasePaths.write, extra: draftFor(core, child)),
              ),
              const SizedBox(height: AppSpacing.sm),
              ZeroButton(
                playSound: false,
                height: 48,
                variant: ZeroButtonVariant.secondary,
                label: l10n.rel_vx_feel_talk,
                onPressed: core == null
                    ? null
                    : () => context.push(ReleasePaths.chat, extra: draftFor(core, child)),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.md),
          children: [
            StaggerIn(
              index: 0,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(l10n.rel_vx_feel_title, style: AppTypography.display.copyWith(color: scheme.onSurface)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.rel_vx_feel_subtitle,
                    style: AppTypography.body.copyWith(color: scheme.onSurfaceVariant, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md + 2),
            for (var r = 0; r < cores.length; r += 2) ...[
              if (r > 0) const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = r; i < r + 2; i++) ...[
                      if (i > r) const SizedBox(width: 10),
                      Expanded(
                        child: i < cores.length
                            ? StaggerIn(
                                index: i + 1,
                                child: _CoreButton(
                                  label: cores[i].label,
                                  color: colorOf(cores[i]),
                                  selected: cores[i].id == _coreId,
                                  onTap: () => setState(() {
                                    _coreId = cores[i].id;
                                    _childId = null;
                                  }),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md + 2),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                boxShadow: AppSpacing.cardShadows(scheme.brightness),
                border: dark ? Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)) : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    core == null ? l10n.rel_vx_feel_kids_hint : l10n.rel_vx_feel_kids_title,
                    style: AppTypography.caption.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  if (core != null) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final k in core.children)
                          _ChildChip(
                            label: k.label,
                            color: colorOf(core),
                            selected: k.id == _childId,
                            onTap: () => setState(() => _childId = k.id == _childId ? null : k.id),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoreButton extends StatelessWidget {
  const _CoreButton({required this.label, required this.color, required this.selected, required this.onTap});

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: selected ? color : scheme.outlineVariant, width: selected ? 2 : 1),
        ),
        elevation: selected ? 3 : 0,
        shadowColor: scheme.shadow.withValues(alpha: 0.4),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 36),
              child: Row(
              children: [
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body.copyWith(
                      color: scheme.onSurface,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChildChip extends StatelessWidget {
  const _ChildChip({required this.label, required this.color, required this.selected, required this.onTap});

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? Color.alphaBlend(color.withValues(alpha: 0.18), scheme.surfaceContainerLow) : scheme.surface,
        shape: StadiumBorder(side: BorderSide(color: selected ? color : scheme.outlineVariant, width: selected ? 2 : 1)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: AppTypography.caption.copyWith(
                    fontSize: 14,
                    color: scheme.onSurface,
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
}
