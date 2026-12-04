import 'package:fitness_app/config.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 리뷰 12/03 (내 정보 화면)
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> openProfile(WidgetTester tester, String role) async {
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);
    demo.switchRole(role);
    demo.update(() => demo.tab = 4);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    if (role == 'guest') {
      await tester.tap(findText('로그인 없이 둘러보기'));
      await tester.pumpAndSettle();
      demo.update(() => demo.tab = 4);
      await tester.pumpAndSettle();
    }
    // 탭 목록은 보이는 곳만 그려서, 아래 묶음까지 내려 둔다
    await tester.scrollUntilVisible(findText('도움·약관'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
  }

  for (final role in ['user', 'guest']) {
    testWidgets('#1 $role 내 정보에 문의하기·약관·처리방침·앱 버전이 있다', (tester) async {
      await openProfile(tester, role);
      expect(findText('도움·약관'), findsOneWidget);
      expect(findText('이용약관'), findsOneWidget);
      expect(findText('개인정보처리방침'), findsOneWidget);
      expect(findText(AppConfig.appVersion), findsOneWidget);
    });
  }

  testWidgets('#1 문의하기에서 이메일 주소를 보여 주고 복사한다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    await openProfile(tester, 'user');
    await tester.ensureVisible(findText('문의하기'));
    await tester.tap(findText('문의하기'));
    await tester.pumpAndSettle();
    expect(findText(AppConfig.supportEmail), findsOneWidget);
    expect(findText('카카오톡으로 문의하기'), findsOneWidget);
    await tester.tap(findText('복사'));
    await tester.pumpAndSettle();
    expect(copied, AppConfig.supportEmail);
    expect(findText('이메일 주소를 복사했어요'), findsOneWidget);
  });

  testWidgets('#1 개인정보처리방침을 누르면 원문 자리 시트가 열린다', (tester) async {
    await openProfile(tester, 'user');
    await tester.ensureVisible(findText('개인정보처리방침'));
    await tester.tap(findText('개인정보처리방침'));
    await tester.pumpAndSettle();
    expect(findTextContaining('전문가 검토를 마친'), findsOneWidget);
  });

  testWidgets('#2 동의한 내용에서 동의한 날짜와 항목을 다시 본다', (tester) async {
    await openProfile(tester, 'user');
    demo.update(() {
      demo.consentedAt = DateTime(2026, 12, 3);
      demo.marketingOptIn = false;
    });
    await tester.pumpAndSettle();
    await tester.ensureVisible(findText('동의한 내용'));
    await tester.tap(findText('동의한 내용'));
    await tester.pumpAndSettle();
    expect(findTextContaining('2026년 12월 3일'), findsOneWidget);
    expect(findTextContaining('건강정보(몸 정보, 식단 사진)'), findsOneWidget);
    expect(findText('받지 않음'), findsOneWidget);
    // 선택 항목에는 체크 표시가 붙지 않는다 (디자인 리뷰 12/04 #2)
    expect(findTextContaining('[선택]'), findsNothing);
    expect(find.ancestor(of: findText('이벤트·혜택 알림 받기 (선택)'), matching: find.byType(BulletList)), findsNothing);
  });

  testWidgets('#2 둘러보기에는 동의한 내용이 없다', (tester) async {
    await openProfile(tester, 'guest');
    expect(findText('동의한 내용'), findsNothing);
  });

  test('#2 로그아웃하면 동의 날짜도 지운다', () {
    demo.consentedAt = DateTime(2026, 12, 3);
    demo.logout();
    expect(demo.consentedAt, isNull);
  });

  testWidgets('#3 계정 삭제 창에 애플과 함께 지워지는 것을 적는다', (tester) async {
    await openProfile(tester, 'user');
    await tester.scrollUntilVisible(findText('계정 삭제'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(findText('계정 삭제'));
    await tester.pumpAndSettle();
    expect(findTextContaining('카카오·구글·애플 고유번호'), findsOneWidget);
    expect(findTextContaining('식단·운동 기록'), findsOneWidget);
  });

  testWidgets('디자인 리뷰 12/04 #1 360px·글씨 2배에서 이메일 주소가 한 줄이고 복사는 아래', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openProfile(tester, 'user');
    tester.view.physicalSize = const Size(360 * 3, 760 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpAndSettle();
    await tester.ensureVisible(findText('문의하기'));
    await tester.tap(findText('문의하기'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final email = tester.getRect(findText(AppConfig.supportEmail));
    final line = tester.getRect(findText('이메일'));
    expect(email.height, lessThan(line.height * 1.5), reason: '주소가 한 줄');
    expect(tester.getRect(findText('복사')).top, greaterThanOrEqualTo(email.bottom - 1));
  });
}
