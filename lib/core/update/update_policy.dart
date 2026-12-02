/// アプリ内アップデートを勧めるかどうかの決まり（Android に依存しない）。
///
/// 新しい版が出たらすぐ勧める。同じ版を断られたら、[gap] あけてから
/// もう一度だけ勧める（毎回の起動で Play の確認画面を出さない）。
class UpdatePolicy {
  const UpdatePolicy({this.gap = const Duration(days: 3)});

  final Duration gap;

  bool shouldAsk({
    required int availableVersionCode,
    required int? lastAskedVersionCode,
    required DateTime? lastAskedAt,
    required DateTime now,
  }) {
    if (lastAskedVersionCode != availableVersionCode || lastAskedAt == null) {
      return true;
    }
    return now.difference(lastAskedAt) >= gap;
  }
}
