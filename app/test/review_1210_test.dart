import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/failure.dart';
import 'package:fitness_app/widgets/streak_week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 리뷰 12/10
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
  });

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  testWidgets('#1 내 기록 최근 7일 요일과 달력은 오늘 날짜 기준이고, 홈과 같은 계산을 쓴다', (tester) async {
    // 고정 날짜 2026-12-07(월): 6일 전은 화요일
    expect(recentDayName(6), '화');
    expect(recentDayName(1), '일');
    expect(recentDayName(0), '오늘');
    await openApp(tester);
    demo.update(() => demo.tab = 3);
    await tester.pumpAndSettle();
    expect(findText('내 기록'), findsWidgets);
    // 디자인 리뷰 12/14 #1 내 기록의 최근 7일도 홈과 같은 동그라미
    expect(find.byType(StreakWeek), findsOneWidget);
    await tester.tap(findText('통계'));
    await tester.pumpAndSettle();
    expect(findText('이번 달 운동 달력 (12월)'), findsOneWidget);
    expect(findText('31'), findsOneWidget);
  });

  testWidgets('#2 홈 연속 기록 줄을 누르면 페이지를 겹치지 않고 내 기록 탭으로, 내 정보에는 같은 줄이 없다', (tester) async {
    await openApp(tester);
    demo.update(() => demo.tab = 0);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(StreakWeek));
    await tester.pumpAndSettle();
    expect(demo.tab, 3);
    expect(find.byType(BackButton), findsNothing);
    demo.update(() => demo.tab = 4);
    await tester.pumpAndSettle();
    expect(findText('연속 기록 · 배지'), findsNothing);
  });

  testWidgets('#3 기록만 한 식단 글을 누르면 사진·메모가 보이고, 지우고 되돌릴 수 있다', (tester) async {
    final post = MealPost('오늘 점심', '샐러드 기록', '', isToday: true, replied: false, recordOnly: true);
    demo.mealPosts.insert(0, post);
    addTearDown(() => demo.mealPosts.remove(post));
    await openApp(tester);
    demo.update(() => demo.tab = 1);
    await tester.pumpAndSettle();
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
    await tester.scrollUntilVisible(findText('샐러드 기록'), 200, scrollable: page);
    await tester.tap(findText('샐러드 기록'));
    await tester.pumpAndSettle();
    expect(findText('식단 사진'), findsOneWidget);
    await tester.tap(findText('지우기'));
    await tester.pumpAndSettle();
    expect(demo.mealPosts.contains(post), isFalse);
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.mealPosts.first, same(post));
  });

  test('#4 오늘 올린 식단 글과 이번 달 AI 횟수는 새로고침 뒤에도 남고, 달이 바뀌면 횟수는 0부터', () async {
    final post = MealPost('오늘 저녁', '기록만', '', isToday: true, hasPhoto: false, replied: false, recordOnly: true);
    demo.update(() {
      demo.mealPosts.insert(0, post);
      demo.aiUsed = 5;
    });
    await demo.save();
    demo.mealPosts.removeWhere((m) => m.isToday);
    demo.aiUsed = 2;
    await demo.load();
    final back = demo.mealPosts.first;
    expect(back.note, '기록만');
    expect(back.recordOnly, isTrue);
    expect(back.hasPhoto, isFalse);
    expect(demo.aiUsed, 5);
    demo.mealPosts.removeWhere((m) => m.isToday);

    final p = await SharedPreferences.getInstance();
    await p.setString('aiUsedMonth', '2000-1');
    await demo.load();
    expect(demo.aiUsed, 0);
    demo.aiUsed = 2;
    demo.mealPosts.removeWhere((m) => m.isToday);
  });

  testWidgets('#5 횟수 소진 창에 식단은 기록만 계속할 수 있다고 알린다', (tester) async {
    await openApp(tester);
    showQuotaExhausted(tester.element(find.byType(Scaffold).first));
    await tester.pumpAndSettle();
    expect(findTextContaining('식단은 AI 답변 없이 사진·메모로 계속 기록할 수 있어요'), findsOneWidget);
  });

  testWidgets('디자인 리뷰 12/10 #3 PT 문의하기는 문의하기 바로 아래, 앱 버전은 맨 끝', (tester) async {
    await openApp(tester);
    demo.update(() => demo.tab = 4);
    await tester.pumpAndSettle();
    final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
    await tester.scrollUntilVisible(findText('앱 버전'), 200, scrollable: page);
    await tester.pumpAndSettle();
    final ask = tester.getRect(findText('문의하기')).top;
    final pt = tester.getRect(findText('PT 문의하기')).top;
    final terms = tester.getRect(findText('이용약관')).top;
    final version = tester.getRect(findText('앱 버전')).top;
    expect(ask < pt && pt < terms, isTrue, reason: '문의하기 → PT 문의하기 → 이용약관');
    expect(findText('PT 문의하기'), findsOneWidget);
    expect(version, greaterThan(pt));
  });

  testWidgets('사용자 요청 12/10 로그인 없이 회원 화면으로 보면 예시 계정이라고 알리고, 로그인 전으로 돌아갈 수 있다', (tester) async {
    demo.switchRole('guest');
    demo.entered = true; // 둘러보기로 홈에 들어온 상태
    await openApp(tester);
    demo.update(() => demo.tab = 0);
    await tester.pumpAndSettle();
    await tester.tap(findText('회원 화면'));
    await tester.pumpAndSettle();
    expect(findText('안녕하세요, 예시 회원님'), findsOneWidget);
    expect(findTextContaining('예시 계정으로 보는 화면이에요'), findsOneWidget);
    // 디자인 리뷰 12/11 #1 이미 골라진 칩을 다시 눌러도 화면이 그대로
    demo.update(() => demo.tab = 1);
    ScaffoldMessenger.of(tester.element(findText('회원 화면'))).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    demo.update(() => demo.tab = 0);
    await tester.pumpAndSettle();
    await tester.tap(findText('회원 화면'));
    await tester.pumpAndSettle();
    expect(findTextContaining('예시 계정으로 보는 화면이에요'), findsNothing);
    expect(demo.role, 'user');
    await tester.tap(findText('로그인 전'));
    await tester.pumpAndSettle();
    expect(demo.isGuest, isTrue);
    expect(findTextContaining('예시 계정으로 보는 화면이에요'), findsNothing, reason: '로그인 전으로 바꿀 때는 알림 띠 없음');
  });
}
