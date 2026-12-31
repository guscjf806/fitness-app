import 'package:fitness_app/logic/format.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/weight_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/31
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester, {double scale = 1}) async {
    tester.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true)
      ..textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 860);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FitnessApp());
    demo.switchRole('user');
    demoNavigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.main, (_) => false);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 #2 몸무게 ± 버튼은 30~250일 때만 나오고, 고쳐 적으면 오류가 사라진다', (tester) async {
    await open(tester);
    demo.weight = '72';
    demo.weightLogs = [];
    showWeightSheet(demoNavigatorKey.currentContext!);
    await tester.pumpAndSettle();
    expect(find.text('+0.5'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '7');
    await tester.pumpAndSettle();
    expect(find.text('+0.5'), findsNothing);
    await tester.tap(findText('기록하기'));
    await tester.pumpAndSettle();
    expect(findTextContaining('사이로 입력해 주세요'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '71');
    await tester.pumpAndSettle();
    expect(findTextContaining('사이로 입력해 주세요'), findsNothing);
    expect(find.text('+0.5'), findsOneWidget);
  });
}
