import 'package:fitness_app/screens/onboarding/food_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/19
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets("#3 못 먹는 음식 칸 이름은 칸 위에 '(선택)'까지 나오고, 화면 읽기에서도 칸 이름이 된다", (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(1200, 3600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: FoodBodyScreen()));
    await tester.pumpAndSettle();
    expect(findText('그 밖에 못 먹는 음식 (선택)'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).decoration!.labelText, isNull);
    expect(tester.getSemantics(find.byType(TextField)).label, contains('그 밖에 못 먹는 음식 (선택)'));
    handle.dispose();
  });
}
