import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/features/release/domain/content_models.dart';
import 'package:zero_app/features/release/domain/quote_pick.dart';

void main() {
  const items = [
    QuoteItem('a', 'A text', 'src a'),
    QuoteItem('b', 'B text', 'src b'),
    QuoteItem('c', 'C text', 'src c'),
  ];

  test('empty list gives null; blank texts are ignored', () {
    expect(QuotePicker.pick(const [], seed: 's'), isNull);
    expect(QuotePicker.pick(const [QuoteItem('x', '  ', '')], seed: 's'), isNull);
  });

  test('same seed gives the same quote (deterministic)', () {
    final first = QuotePicker.pick(items, seed: 'session-1');
    for (var i = 0; i < 5; i++) {
      expect(QuotePicker.pick(items, seed: 'session-1')!.id, first!.id);
    }
  });

  test('recent ids are avoided while others exist', () {
    for (final seed in ['1', '2', '3', '4', '5', '6', '7', '8']) {
      final q = QuotePicker.pick(items, seed: seed, recentIds: const ['a', 'b'])!;
      expect(q.id, 'c', reason: seed);
    }
  });

  test('when everything is recent, only the latest one is avoided', () {
    for (final seed in ['1', '2', '3', '4', '5', '6', '7', '8']) {
      final q = QuotePicker.pick(items, seed: seed, recentIds: const ['a', 'b', 'c'])!;
      expect(q.id, isNot('c'), reason: seed);
    }
  });

  test('different seeds reach different quotes', () {
    final ids = {for (var i = 0; i < 40; i++) QuotePicker.pick(items, seed: 'seed$i')!.id};
    expect(ids.length, greaterThan(1));
  });

  test('a single quote is always returned', () {
    expect(QuotePicker.pick(const [QuoteItem('only', 'T', '')], seed: 's', recentIds: const ['only'])!.id, 'only');
  });
}
