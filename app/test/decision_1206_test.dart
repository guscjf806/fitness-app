import 'package:fitness_app/main.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 결정 d1206-1 = ask-next-open: 운동 중에 나간 채 다음 날이 되면, 다음에 앱을 열 때 어제 운동을 기록할지 묻는다
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
    resetStaleSessionAsk();
  });
  tearDown(() {
    demo.session = null;
    demo.lastWeights.remove('벤치프레스');
  });

  WorkoutSession yesterday({bool done = true}) {
    final x = SessionExercise('벤치프레스', '8~12개', 2);
    x.sets.first
      ..kg = '40'
      ..done = done;
    return WorkoutSession([x], atHome: false, startedAt: DateTime.now().subtract(const Duration(days: 1)));
  }

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
  }

  testWidgets('어제 하던 운동이 있으면 열 때 묻고, 기록하면 무게를 남기고 닫는다', (tester) async {
    demo.session = yesterday();
    await openApp(tester);
    expect(findText('어제 하던 운동이 있어요'), findsOneWidget);
    await tester.tap(findText('어제 기록으로 남기기'));
    await tester.pumpAndSettle();
    expect(demo.session, isNull);
    expect(demo.lastWeights['벤치프레스'], '40');
    expect(demo.workoutDone, isFalse, reason: '오늘 완료로 세지 않는다');
  });

  testWidgets('지우면 되돌릴 수 있다', (tester) async {
    final s = yesterday();
    demo.session = s;
    await openApp(tester);
    await tester.tap(findText('지우기'));
    await tester.pumpAndSettle();
    expect(demo.session, isNull);
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.session, same(s));
  });

  testWidgets('오늘 시작한 운동은 묻지 않는다', (tester) async {
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 2)], atHome: false);
    await openApp(tester);
    expect(findText('어제 하던 운동이 있어요'), findsNothing);
    expect(demo.session, isNotNull);
  });

  testWidgets('체크한 세트가 없으면 묻지 않고 지우고 알림 띠로 알린다 (사용자 요청 2026-12-10)', (tester) async {
    final s = yesterday(done: false);
    demo.session = s;
    await openApp(tester);
    expect(findText('어제 하던 운동이 있어요'), findsNothing);
    expect(demo.session, isNull);
    expect(findTextContaining('체크한 세트가 없어서 지웠어요'), findsOneWidget);
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.session, same(s));
  });
}
