import 'package:flutter_test/flutter_test.dart';

import 'package:ar_learning_app/main.dart';

void main() {
  testWidgets('App renders root widget', (WidgetTester tester) async {
    await tester.pumpWidget(const ARLearningApp(startupError: 'test'));
    expect(find.textContaining('Setup Required'), findsOneWidget);
  });
}
