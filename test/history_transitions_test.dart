import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vavaka/widgets/history_transitions.dart';

void main() {
  Future<NavigatorState> pumpApp(
    WidgetTester tester,
    bool Function() flag,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          pageTransitionsTheme: PageTransitionsTheme(
            builders: {
              for (final platform in TargetPlatform.values)
                platform: HistoryAwareTransitionsBuilder(
                  const CupertinoPageTransitionsBuilder(),
                  browserNavigated: flag,
                ),
            },
          ),
        ),
        home: const Text('list'),
      ),
    );
    return tester.state<NavigatorState>(find.byType(Navigator));
  }

  void push(NavigatorState navigator) => navigator.push(
    MaterialPageRoute<void>(builder: (_) => const Text('reader')),
  );

  testWidgets('app navigation animates', (tester) async {
    final navigator = await pumpApp(tester, () => false);
    push(navigator);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopLeft(find.text('reader')).dx, greaterThan(0));
  });

  testWidgets('browser back and forward show the page at once', (tester) async {
    final navigator = await pumpApp(tester, () => true);
    push(navigator);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopLeft(find.text('reader')).dx, 0);
    expect(tester.getTopLeft(find.text('list')).dx, lessThanOrEqualTo(0));
    await tester.pumpAndSettle();

    navigator.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopLeft(find.text('list')).dx, 0);
    expect(tester.getTopLeft(find.text('reader')).dx, 800);
    await tester.pumpAndSettle();
    expect(find.text('reader'), findsNothing);
  });
}
