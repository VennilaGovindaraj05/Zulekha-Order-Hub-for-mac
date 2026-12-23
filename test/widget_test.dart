
import 'package:flutter_test/flutter_test.dart';
import 'package:zulekha_food_app_v2/main.dart';

void main() {
  testWidgets('Zulekha Order Hub login screen loads',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ZulekhaOrderHub());

    expect(find.text('WELCOME BACK'), findsOneWidget);
    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.text('Client portal'), findsOneWidget);
    expect(find.text('Area Manager'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
