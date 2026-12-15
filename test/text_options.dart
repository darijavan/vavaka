import 'package:flutter_test/flutter_test.dart';
import 'package:vavaka/copy.dart';

/// Expands the reader's Aa button into its size and font controls.
Future<void> openTextOptions(WidgetTester tester) async {
  await tester.tap(find.byTooltip(Copy.textOptions));
  await tester.pumpAndSettle();
}
