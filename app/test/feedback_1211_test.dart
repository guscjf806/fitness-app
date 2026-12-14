import 'package:fitness_app/main.dart';
import 'package:fitness_app/services/auth_service.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent, Session, User;

import 'finders.dart';
import 'review_1105_test.dart' show fakeSession;

/// 상사 의견 12/11: 로그아웃 뒤 같은 계정으로 다시 로그인하면 동의 화면 없이 바로 들어간다
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('guest');
    demo.consented = false;
    demo.consentedAccounts.clear();
    AuthService.resetForTest();
  });
  tearDown(AuthService.resetForTest);

  testWidgets('처음 로그인만 동의를 묻고, 로그아웃 뒤 다시 로그인하면 바로 홈', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();

    AuthService.onAuthChange(AuthChangeEvent.signedIn, fakeSession(name: '상사'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '시작하기 전에'), findsOneWidget);
    // 동의 화면에는 버튼을 가리는 '로그인했어요' 알림 띠가 뜨지 않는다
    expect(findTextContaining('로그인했어요'), findsNothing);
    await tester.tap(findText('전체 동의 (선택 항목 포함)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(findText('동의하고 시작하기'));
    await tester.tap(findText('동의하고 시작하기'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '시작하기 전에'), findsNothing);

    demo.logout();
    AuthService.onAuthChange(AuthChangeEvent.signedOut, null);
    await tester.pumpAndSettle();
    // 새로고침처럼 폰에 저장된 값을 다시 읽어도
    await demo.save();
    await demo.load();

    AuthService.onAuthChange(AuthChangeEvent.signedIn, fakeSession(name: '상사'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '시작하기 전에'), findsNothing, reason: '같은 계정은 동의를 다시 묻지 않는다');
    expect(demo.consented, isTrue);
  });

  testWidgets('다른 폰·브라우저에서 동의한 계정은 이 폰에 기록이 없어도 동의를 묻지 않는다', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    final session = Session(
      accessToken: 'test',
      tokenType: 'bearer',
      user: User(
        id: 'other-device-user',
        appMetadata: const {'provider': 'kakao'},
        userMetadata: const {'name': '상사', 'consented_at': '2026-12-11T02:56:00Z', 'marketing_opt_in': false},
        aud: 'authenticated',
        createdAt: '2026-12-11',
      ),
    );
    AuthService.onAuthChange(AuthChangeEvent.signedIn, session);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '시작하기 전에'), findsNothing);
    expect(demo.consented, isTrue);
    expect(demo.consentedAccounts, contains('other-device-user'));
    expect(findTextContaining('상사님, 로그인했어요'), findsOneWidget);
  });
}
