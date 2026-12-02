import 'package:flutter/material.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'in_app_update_controller.dart';

/// 新しい版のダウンロードが終わったときに、タブのある画面の下（タブのすぐ上）に
/// 出す帯。文字を大きくしても崩れないよう、幅が足りなければボタンを次の行に送る。
class UpdateReadyBar extends ConsumerWidget {
  const UpdateReadyBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updates = ref.watch(inAppUpdateProvider);
    if (!updates.showBar) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Semantics(
        container: true,
        liveRegion: true,
        label: l10n.update_ready,
        child: Material(
          key: const ValueKey('update-ready-bar'),
          color: scheme.inverseSurface,
          elevation: 6,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: ExcludeSemantics(
                    child: Text(
                      l10n.update_ready,
                      style: TextStyle(color: scheme.onInverseSurface, fontSize: 14),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: updates.later,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.onInverseSurface,
                    minimumSize: const Size(48, 48),
                  ),
                  child: Text(l10n.update_later),
                ),
                TextButton(
                  onPressed: updates.restart,
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.inversePrimary,
                    minimumSize: const Size(48, 48),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  child: Text(l10n.update_restart),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
