import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/services/auth_service.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/widgets/stale_session.dart';
import 'package:fitness_app/widgets/weight_sheet.dart';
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

  /// 앱을 뒤로 보냈다가 다시 앞으로 가져온다. 실제 폰처럼 상태를 차례대로 거친다
  void leaveAndReturn(WidgetTester tester) {
    for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
      AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(st);
    }
  }

  WorkoutSession yesterday() {
    final x = SessionExercise('벤치프레스', '8~12개', 2);
    x.sets.first
      ..kg = '40'
      ..done = true;
    return WorkoutSession([x], atHome: false, startedAt: DateTime.now().subtract(const Duration(days: 1)));
  }

  testWidgets('#2 뒤에 두었던 앱을 다시 열면 묻고, 지운 뒤 되돌리면 다음에 열 때 다시 묻는다', (tester) async {
    resetStaleSessionAsk();
    addTearDown(() => demo.session = null);
    await openApp(tester);
    demo.session = yesterday(); // 앱을 켜 둔 채 날짜가 넘어간 상태
    leaveAndReturn(tester);
    await tester.pumpAndSettle();
    expect(findText('어제 하던 운동이 있어요'), findsOneWidget);
    await tester.tap(findText('지우기'));
    await tester.pumpAndSettle();
    await tester.tap(findText('되돌리기'));
    await tester.pumpAndSettle();
    expect(demo.session, isNotNull);
    leaveAndReturn(tester);
    await tester.pumpAndSettle();
    expect(findText('어제 하던 운동이 있어요'), findsOneWidget);
    await tester.tap(findText('어제 기록으로 남기기'));
    await tester.pumpAndSettle();
    expect(demo.session, isNull);
  });

  testWidgets('#2 운동 탭 이어서 하기를 눌러도 어제 운동이면 먼저 묻는다', (tester) async {
    resetStaleSessionAsk();
    addTearDown(() => demo.session = null);
    await openApp(tester);
    demo.update(() {
      demo.session = yesterday();
      demo.tab = 2;
    });
    await tester.pumpAndSettle();
    // 디자인 리뷰 12/12 #2 어제 남은 운동이면 버튼 글이 '어제 운동 정리하기'
    final go = findText('어제 운동 정리하기');
    await tester.ensureVisible(go);
    await tester.tap(go);
    await tester.pumpAndSettle();
    expect(findText('어제 하던 운동이 있어요'), findsOneWidget);
    await tester.tap(findText('어제 기록으로 남기기'));
    await tester.pumpAndSettle();
    expect(demo.session, isNull);
    expect(findText('운동 시작'), findsOneWidget, reason: '어제 운동을 이어 가지 않는다');
  });

  test('#3 몸무게는 쉼표 소수점과 앞뒤 공백도 읽고, 정리한 숫자로 저장한다', () {
    expect(parseKg('72,5'), 72.5);
    expect(parseKg(' 72 '), 72);
    expect(parseKg('72.'), 72);
    expect(parseKg('abc'), isNull);
    expect(formatKg(parseKg(' 72. ')!), '72');
  });

  testWidgets('#3 쉼표로 적어도 기록되고 몸무게 값이 깔끔하게 남는다', (tester) async {
    final logs = [...demo.weightLogs];
    final weight = demo.weight;
    addTearDown(() {
      demo.weightLogs = logs;
      demo.weight = weight;
    });
    await openApp(tester);
    showWeightSheet(tester.element(find.byType(Scaffold).first));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, ' ${weight.split('.').first},5 ');
    await tester.tap(findText(demo.weightLoggedThisWeek ? '고치기' : '기록하기'));
    await tester.pumpAndSettle();
    expect(findText('30~250kg 사이로 입력해 주세요.'), findsNothing);
    expect(demo.weight, '${weight.split('.').first}.5');
  });

  testWidgets('디자인 리뷰 12/12 #1 운동 진행 화면이 위에 있으면 앱을 다시 열어도 묻지 않는다', (tester) async {
    resetStaleSessionAsk();
    addTearDown(() => demo.session = null);
    await openApp(tester);
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 2)], atHome: false);
    demoNavigatorKey.currentState!.pushNamed(Routes.session);
    await tester.pumpAndSettle();
    // 자정을 넘겨 운동하던 중
    final late = yesterday();
    demo.session = late;
    leaveAndReturn(tester);
    await tester.pumpAndSettle();
    expect(findText('어제 하던 운동이 있어요'), findsNothing);
    expect(demo.session, same(late));
  });
}
