import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 리뷰 11/07
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
  });

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  testWidgets('#1 연결을 끊은 뒤 로그아웃하면 다음 사람에게 앞사람 일지가 보이지 않는다', (tester) async {
    await start(tester);
    demo.ptEnded = true;
    demo.logout();
    await tester.pumpAndSettle();
    expect(demo.ptEnded, isFalse);
    demo.ptEnded = true; // 데모 바로 비회원이 되어도 앞사람 일지를 보이지 않는다
    addTearDown(() => demo.ptEnded = false);
    demo.switchRole('guest');
    await tester.pumpAndSettle();
    await tester.tap(findText('로그인 없이 둘러보기'));
    await tester.pumpAndSettle();
    demo.update(() => demo.tab = 3);
    await tester.pumpAndSettle();
    // 1차 둘러보기의 네 번째 탭은 '내 기록' (결정 d1201-3)
    expect(findTextContaining('예시 기록이에요'), findsOneWidget);
    expect(findTextContaining('연결이 끊겼어요'), findsNothing);
  });
  testWidgets('#2 일부만 끝내면 운동 탭에 한 운동만 체크로 보인다', (tester) async {
    await start(tester);
    final items = demo.week[0].items;
    demo.update(() {
      demo.workoutDone = true;
      demo.checked
        ..clear()
        ..add(items.first.name);
      demo.tab = 2;
    });
    addTearDown(() {
      demo.workoutDone = false;
      demo.checked.clear();
    });
    await tester.pumpAndSettle();
    final on = tester.widgetList<CheckCircle>(find.byType(CheckCircle)).where((c) => c.on).length;
    expect(on, 1);
    expect(items.length, greaterThan(1));
  });
  testWidgets('#3 로그아웃하면 앞사람 기록이 남지 않고, 로그인 방법 안내만 남는다', (tester) async {
    await start(tester);
    demo.lastWeights['벤치프레스'] = '60';
    demo.favorites.add('deadlift');
    demo.eatenMeals.add('아침');
    demo.homeGear = ['덤벨'];
    demo.restMode = true;
    demo.lastLoginProvider = '카카오';
    addTearDown(() => demo.lastLoginProvider = null);
    demo.logout();
    await tester.pumpAndSettle();
    expect(demo.lastWeights, isEmpty);
    expect(demo.favorites, isEmpty);
    expect(demo.eatenMeals, isEmpty);
    expect(demo.homeGear, isEmpty);
    expect(demo.restMode, isFalse);
    expect(demo.lastLoginProvider, '카카오');
  });
  testWidgets('#6 선생님 홈에서 고른 회원이 미션 칸에 미리 골라지고, 회원이 없으면 안내만', (tester) async {
    await start(tester);
    demo.switchRole('trainer');
    addTearDown(() {
      demo.removedMembers.clear();
      demo.missionMember = null;
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(findText('이도현').last, 100, scrollable: find.byType(Scrollable).first);
    // 회원 줄에 남은 PT 줄이 생겨 아래 탭 막대에 가리지 않게 위로 올린다 (리뷰 11/30 #4)
    await tester.ensureVisible(findText('이도현').last);
    await tester.pumpAndSettle();
    await tester.tap(findText('이도현').last);
    await tester.pumpAndSettle();
    expect(demo.tab, 3);
    // 위에 남은 PT 횟수 목록이 생겨 미션 칸까지 스크롤
    await tester.scrollUntilVisible(findText('이도현 회원님께 보내기'), 200, scrollable: find.byType(Scrollable).first);
    expect(findText('이도현 회원님께 보내기'), findsOneWidget);
    demo.update(() {
      demo.removedMembers.addAll(members);
      demo.tab = 0;
    });
    await tester.pumpAndSettle();
    expect(findTextContaining('연결된 회원이 없어요'), findsOneWidget);
    expect(findText('이번 주 미션'), findsNothing);
  });
  testWidgets('리뷰 11/11 #5 계정 삭제는 무엇이 지워지는지 확인한 뒤 로그아웃한다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
    tester.view.physicalSize = const Size(1200, 3600);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    demo.update(() => demo.tab = 4);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(findText('계정 삭제'), 200,
        scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    await tester.pumpAndSettle();
    await tester.tap(findText('계정 삭제'));
    await tester.pumpAndSettle();
    expect(findTextContaining('되돌릴 수 없어요'), findsOneWidget);
    await tester.tap(findText('지우기'));
    await tester.pump(const Duration(seconds: 1));
    expect(demo.isGuest, isTrue);
  });
  testWidgets('디자인 리뷰 11/12 #1 로그인한 회원 내 정보에 식단·루틴 새로 만들기 줄이 있다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
    tester.view.physicalSize = const Size(1200, 3600);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    demo.update(() => demo.tab = 4);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(findText('식단·루틴 새로 만들기'), 200,
        scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    expect(findText('식단·루틴 새로 만들기'), findsOneWidget);
  });
}
