import 'package:fitness_app/main.dart';
import 'package:fitness_app/services/auth_service.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import 'finders.dart';
import 'review_1105_test.dart' show fakeSession;

/// 사용자 리뷰 12/11
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
    AuthService.resetForTest();
  });
  tearDown(AuthService.resetForTest);

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  testWidgets('#1 실제 로그인이 확인되면 홈의 로그인 전 칩이 사라진다', (tester) async {
    await openApp(tester);
    expect(findText('로그인 전'), findsOneWidget);
    AuthService.onAuthChange(AuthChangeEvent.signedIn, fakeSession(name: '현철'));
    await tester.pumpAndSettle();
    expect(findText('안녕하세요, 현철님'), findsOneWidget);
    expect(findText('로그인 전'), findsNothing);
  });
}
