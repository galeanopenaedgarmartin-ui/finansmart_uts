import 'package:flutter_test/flutter_test.dart';
import 'package:finansmart_uts/main.dart';

void main() {
  testWidgets('FinanSmart carga correctamente', (WidgetTester tester) async {
    await tester.pumpWidget(const FinanSmartApp());
    expect(find.text('FinanSmart'), findsOneWidget);
  });
}
