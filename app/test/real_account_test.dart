import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/logic/log_memo.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/screens/logbook/log_write_model.dart';
import 'package:fitness_app/services/auth_service.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:fitness_app/widgets/streak_week.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent, Session, User;

import 'finders.dart';

Session _session(String id) => Session(
      accessToken: 'test',
      tokenType: 'bearer',
      user: User(
        id: id,
        appMetadata: const {'provider': 'kakao'},
        userMetadata: const {'name': '회원', 'consented_at': '2026-12-11T02:56:00Z'},
        aud: 'authenticated',
        createdAt: '2026-11-11',
      ),
    );

String _key(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// 실제로 로그인한 회원에게 예시 데이터가 내 기록처럼 보이지 않는지
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.clearAccountData();
    demo.switchRole('guest');
    AuthService.resetForTest();
  });
  tearDown(() {
    AuthService.resetForTest();
    demo.clearAccountData();
    clearLogDrafts();
  });

  Future<void> login(WidgetTester tester, String id) async {
    tester.view.physicalSize = const Size(1200, 2400);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    AuthService.onAuthChange(AuthChangeEvent.signedIn, _session(id));
    await tester.pumpAndSettle();
  }

  testWidgets('처음 로그인한 회원은 연속 기록 0일, 예시 글·예시 사용 횟수가 없다', (tester) async {
    await login(tester, 'a');
    expect(demo.role, 'user');
    expect((demo.streak, demo.longestStreak, demo.aiUsed), (0, 0, 0));
    expect(demo.mealPosts, isEmpty);
    expect([for (var k = 1; k < 7; k++) dayMarkAgo(k)], everyElement(DayMark.none));
  });

  testWidgets('운동한 날과 식단만 기록한 날을 이어 세고, 빈 날에서 끊긴다', (tester) async {
    await login(tester, 'a');
    final t = demo.today;
    DateTime ago(int n) => DateTime(t.year, t.month, t.day - n);
    demo.planMade = false; // 쉬는 날 없이
    demo.extraWorkoutDays.addAll([_key(ago(1)), _key(ago(3)), _key(ago(5)), _key(ago(6)), _key(ago(7)), _key(ago(8))]);
    demo.mealRecordDays.add(_key(ago(2)));
    expect(demo.streak, 3);
    expect(demo.longestStreak, 4);
    demo.restModeDays.add(_key(ago(4)));
    expect(demo.streak, 8, reason: '쉬기 모드로 쉰 날은 이어진다');
  });

  testWidgets('실제 회원은 아무 숫자 6자리로 PT에 연결되지 않는다', (tester) async {
    await login(tester, 'a');
    demoNavigatorKey.currentState!.pushNamed(Routes.ptCode);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    await tester.tap(findText('연결하기'));
    await tester.pumpAndSettle();
    expect(demo.role, 'user');
    expect(findTextContaining('PT 코드 연결은 아직 준비 중이에요'), findsOneWidget);
  });

  testWidgets('로그인이 끊긴 뒤 같은 계정이면 기록이 이어지고, 다른 계정이면 지워진다', (tester) async {
    await login(tester, 'a');
    demo.update(() => demo.weight = '88');
    AuthService.onAuthChange(AuthChangeEvent.signedOut, null);
    await tester.pumpAndSettle();
    AuthService.onAuthChange(AuthChangeEvent.signedIn, _session('a'));
    await tester.pumpAndSettle();
    expect(demo.weight, '88');
    AuthService.onAuthChange(AuthChangeEvent.signedOut, null);
    await tester.pumpAndSettle();
    AuthService.onAuthChange(AuthChangeEvent.signedIn, _session('b'));
    await tester.pumpAndSettle();
    expect(demo.weight, isEmpty);
    expect(demo.role, 'user');
  });

  testWidgets('대체 음식은 접혀 있고, 누르면 모든 끼니에 보인다', (tester) async {
    await login(tester, 'a');
    demo.update(() => demo.tab = 1);
    await tester.pumpAndSettle();
    expect(findTextContaining('없으면 →'), findsNothing);
    await tester.tap(findText('대체 음식 보기'));
    await tester.pumpAndSettle();
    expect(findTextContaining('없으면 →'), findsWidgets);
    expect(findText('대체 음식 접기'), findsOneWidget);
  });

  testWidgets('홈에서 끼니 동그라미를 한 번 누르면 바로 기록된다', (tester) async {
    await login(tester, 'a');
    final meal = demo.todayMeals.first;
    final check = find.byTooltip('${meal.title} 먹었어요');
    await tester.scrollUntilVisible(check, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(check);
    await tester.pumpAndSettle();
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(demo.eatenAmount(meal.title), '다 먹음');
    expect(demo.todayEatenKcal, meal.kcal);
    expect(find.byType(SnackBar), findsNothing, reason: '동그라미로 보이니 알림을 띄우지 않는다');
    demoNavigatorKey.currentState!.pushNamed(Routes.records);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('첫 식단 배지, 받았어요'), findsOneWidget);
  });

  testWidgets('식단 탭을 옆으로 밀면 다음 날 식단이 보인다', (tester) async {
    await login(tester, 'a');
    demo.update(() => demo.tab = 1);
    await tester.pumpAndSettle();
    final next = demo.mealsOn((demo.todayIndex + 1) % 7).first.foods.first.name;
    if (demo.todayIndex == 6) return;
    await tester.fling(find.byType(DaySwipe).first, const Offset(-250, 0), 1200);
    await tester.pumpAndSettle();
    expect(findText(next), findsWidgets);
  });

  testWidgets('로그인 창을 닫으면 보던 화면이 그대로다', (tester) async {
    await login(tester, 'a');
    demo.switchRole('guest');
    await tester.pumpAndSettle();
    demoNavigatorKey.currentState!.pushNamed(Routes.login);
    await tester.pumpAndSettle();
    expect(find.byType(CloseButton), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(CloseButton), findsNothing);
    expect(demoNavigatorKey.currentState!.canPop(), isFalse, reason: '뒤에 있던 화면으로 바로 돌아온다');
  });

  test('임시 저장한 일지와 보낸 일지는 앱을 다시 열어도 남는다', () async {
    final row = LogRow.fromItem(workoutLogs.first.items.first)..videos.add('바벨 스쿼트 영상 · 0:12');
    logDrafts['박서연'] = LogDraft(DateTime(2026, 12, 7), [row], '꾸준해요', '좋아요', memo: '메모', memoReadText: '메모', memoRead: MemoResult()..member = '박서연');
    row.aiWritten = true;
    demo.sentLogs['이도현'] = [workoutLogs.first];
    await demo.save();
    final before = row.fingerprint;
    logDrafts.clear();
    demo.sentLogs.clear();
    await demo.load();
    expect(logDrafts['박서연']!.rows.single.fingerprint, before);
    expect(logDrafts['박서연']!.memo, '메모');
    expect(logDrafts['박서연']!.memoRead!.member, '박서연');
    expect(logDrafts['박서연']!.rows.single.aiWritten, isTrue);
    expect(demo.sentLogs['이도현']!.single.items.map((i) => i.dose), workoutLogs.first.items.map((i) => i.dose));
  });
}
