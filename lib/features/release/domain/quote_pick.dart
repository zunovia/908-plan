// 完了画面に添える短い言葉の選び方。純 Dart（flutter を import しない）。
// セッション id から決まる（同じ完了画面は同じ言葉）。直近に出したものは避ける。

import 'content_models.dart';

class QuotePicker {
  const QuotePicker._();

  /// 直近として覚えておく数（言葉の数より少なくすること。ここでは 30 語に対し 20）。
  static const int recentSize = 20;

  /// [items] から [seed]（セッション id）で 1 つ選ぶ。[recentIds] に無いものを優先する。
  /// 全部が直近なら、直近 1 つだけを避ける。items が空なら null。
  static QuoteItem? pick(List<QuoteItem> items, {required String seed, List<String> recentIds = const []}) {
    final usable = items.where((i) => i.text.trim().isNotEmpty).toList();
    if (usable.isEmpty) return null;
    final fresh = usable.where((i) => !recentIds.contains(i.id)).toList();
    List<QuoteItem> pool;
    if (fresh.isNotEmpty) {
      pool = fresh;
    } else {
      final last = recentIds.isEmpty ? null : recentIds.last;
      pool = usable.length > 1 ? usable.where((i) => i.id != last).toList() : usable;
    }
    return pool[_hash(seed) % pool.length];
  }

  /// 32 bit の安定したハッシュ（FNV-1a）。Dart の hashCode は実行ごとに変わりうるので使わない。
  static int _hash(String s) {
    var h = 0x811c9dc5;
    for (final c in s.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h;
  }
}
