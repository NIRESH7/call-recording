import 'package:flutter_test/flutter_test.dart';
import 'package:sales_crm_mobile/main.dart';

void main() {
  testWidgets('App renders login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const SalesCrmApp());
    expect(find.text('Sales CRM & Call Recorder'), findsOneWidget);
  });
}
