import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/24
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('user');
    resetStaleSessionAsk();
    demo.dateOverride = DateTime(2026, 12, 8); // 화요일
    demo.todayOverride = 1;
    demo.daysPerWeek = '6일';
  });
  tearDown(() {
    demo.logout();
    demo.dateOverride = DateTime(2026, 12, 7);
    demo.todayOverride = 0;
  });

  Future<void> openWorkout(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    demo.tab = 2;
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(findText(text).last);
    await tester.pumpAndSettle();
    await tester.tap(findText(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 체크 동그라미는 오늘 칸에만 있다', (tester) async {
    await openWorkout(tester);
    expect(find.byType(CheckCircle), findsNWidgets(demo.week[1].items.length));
    for (final day in ['월', '수']) {
      await tap(tester, day);
      expect(find.byType(CheckCircle), findsNothing);
      expect(findText(demo.week[day == '월' ? 0 : 2].items.first.name), findsOneWidget);
    }
    // 오늘은 완료한 뒤에도 체크한 것이 보인다 (리뷰 11/07 #2)
    demo.update(() {
      demo.checked.add(demo.week[1].items.first.name);
      demo.markWorkoutDone();
    });
    await tap(tester, '화');
    expect(find.byType(CheckCircle), findsNWidgets(demo.week[1].items.length));
  });

  testWidgets('#2 운동 추가는 어제 완료 칸에서 숨기고, 다른 요일에서는 오늘에 넣는다고 적는다', (tester) async {
    await openWorkout(tester);
    expect(findText('+ 운동 추가'), findsOneWidget);
    await tap(tester, '월');
    expect(findText('어제 운동 완료로 표시'), findsOneWidget);
    expect(findTextContaining('추가'), findsNothing);
    await tap(tester, '수');
    expect(findText('+ 운동 추가'), findsNothing);
    expect(findText('+ 오늘 운동에 추가'), findsOneWidget);
  });

  testWidgets('#3 어제 칸에 완료 버튼이 없으면 안내도 오늘만 말한다', (tester) async {
    await openWorkout(tester);
    await tap(tester, '수');
    expect(findText('운동 완료는 오늘(화)과 어제(월) 루틴에서만 누를 수 있어요.'), findsOneWidget);
    // 월요일의 어제(일)는 쉬는 날이다
    demo.update(() {
      demo.dateOverride = DateTime(2026, 12, 7);
      demo.todayOverride = 0;
    });
    await tester.pumpAndSettle();
    expect(demo.week[6].isRest, isTrue);
    await tap(tester, '수');
    expect(findText('운동 완료는 오늘(월) 루틴에서만 누를 수 있어요.'), findsOneWidget);
  });

  testWidgets('#4 가운데 뜨는 확인 창 제목은 아래 창 제목과 같은 크기다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(builder: (c) => TextButton(onPressed: () => confirmDialog(c, title: '로그아웃할까요?', keepLabel: '그만두기', okLabel: '로그아웃'), child: const Text('열기'))),
    ));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    final style = DefaultTextStyle.of(tester.element(findText('로그아웃할까요?'))).style;
    expect((style.fontSize, style.fontWeight), (AppText.title.fontSize, AppText.title.fontWeight));
  });
}
