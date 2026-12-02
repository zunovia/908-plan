import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/shared/motion/motion.dart';

Widget _app(Widget child, {bool disableAnimations = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  group('reduceMotionOf', () {
    testWidgets('false by default, true when the device asks to reduce motion', (tester) async {
      late bool seen;
      Widget probe() => Builder(builder: (c) {
            seen = reduceMotionOf(c);
            return const SizedBox();
          });
      await tester.pumpWidget(_app(probe()));
      expect(seen, isFalse);
      await tester.pumpWidget(_app(probe(), disableAnimations: true));
      expect(seen, isTrue);
    });

    testWidgets('Motion.of gives zero duration when reduced', (tester) async {
      late Duration d;
      await tester.pumpWidget(_app(
        Builder(builder: (c) {
          d = Motion.of(c, Motion.page);
          return const SizedBox();
        }),
        disableAnimations: true,
      ));
      expect(d, Duration.zero);
    });
  });

  group('CountUpText', () {
    testWidgets('counts up from 0 to the value', (tester) async {
      await tester.pumpWidget(_app(const CountUpText(value: 72)));
      expect(find.text('0'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 350));
      final mid = int.parse((tester.widget<Text>(find.byType(Text)).data)!);
      expect(mid, inInclusiveRange(1, 71));
      await tester.pumpAndSettle();
      expect(find.text('72'), findsOneWidget);
    });

    testWidgets('shows the final value at once when motion is reduced', (tester) async {
      await tester.pumpWidget(_app(const CountUpText(value: 72), disableAnimations: true));
      expect(find.text('72'), findsOneWidget);
    });

    testWidgets('uses the formatter', (tester) async {
      await tester.pumpWidget(
        _app(CountUpText(value: 5, format: (n) => '$n days'), disableAnimations: true),
      );
      expect(find.text('5 days'), findsOneWidget);
    });
  });

  group('StaggerIn', () {
    testWidgets('later items appear after earlier ones', (tester) async {
      await tester.pumpWidget(_app(const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StaggerIn(index: 0, child: Text('a')),
          StaggerIn(index: 3, child: Text('b')),
        ],
      )));
      await tester.pump(const Duration(milliseconds: 100));
      double opacity(String t) => tester
          .widget<Opacity>(find.ancestor(of: find.text(t), matching: find.byType(Opacity)).first)
          .opacity;
      expect(opacity('a'), greaterThan(0));
      expect(opacity('b'), 0);
      await tester.pumpAndSettle();
      expect(opacity('b'), 1);
    });

    testWidgets('is shown immediately when motion is reduced', (tester) async {
      await tester.pumpWidget(_app(const StaggerIn(index: 5, child: Text('x')), disableAnimations: true));
      final o = tester.widget<Opacity>(find.ancestor(of: find.text('x'), matching: find.byType(Opacity)).first);
      expect(o.opacity, 1);
    });
  });
}
