import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/screens/meal.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:fitness_app/widgets/exercise_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/03·12/05: 폭 360px, 큰 글씨
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.switchRole('user');
  });

  Future<void> open(WidgetTester tester, double scale, String route, {Object? arguments}) async {
    tester.view.physicalSize = const Size(360 * 3, 760 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const FitnessApp());
    await tester.pumpAndSettle();
    demoNavigatorKey.currentState!.pushNamed(route, arguments: arguments);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 글씨 2배에서 운동 대체 시트의 이름은 단어로 줄바꿈하고 장비는 이름 아래', (tester) async {
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 3)], atHome: false);
    addTearDown(() => demo.session = null);
    await open(tester, 2.0, Routes.session);
    // 큰 글씨에서는 칩이 아래 고정 버튼에 가려질 수 있어 칩을 직접 누른다
    tester.widget<ActionChip>(find.widgetWithText(ActionChip, '운동 대체')).onPressed!();
    await tester.pumpAndSettle();
    expect(findText('운동 대체'), findsNWidgets(2), reason: '시트가 열림');
    expect(tester.takeException(), isNull);
    // 시트 안의 운동 줄: 이름은 WordText, 장비는 이름 아래
    final rows = find.ancestor(of: find.byType(ExerciseFigureView), matching: find.byType(LineRow));
    expect(rows, findsWidgets);
    final first = rows.first;
    final name = tester.getRect(find.descendant(of: first, matching: find.byType(WordText)).first);
    final equip = tester.getRect(find.descendant(of: first, matching: find.byType(Muted)).first);
    expect(equip.top, greaterThanOrEqualTo(name.bottom - 1), reason: '장비는 이름 아래');
  });

  testWidgets('#2 글씨 2배에서 강도 설명의 둘째 줄은 설명 시작선에 맞춘다', (tester) async {
    await open(tester, 2.0, Routes.condition);
    expect(tester.takeException(), isNull);
    final name = tester.getRect(find.descendant(of: find.byType(Table), matching: findText('상')));
    final desc = tester.getRect(findText('주 6회 이상 또는 고강도'));
    expect(desc.left, greaterThan(name.right), reason: '설명은 이름 오른쪽에서 시작');
    expect(desc.height, greaterThan(name.height), reason: '360px·2배에서는 두 줄');
    expect(find.bySemanticsLabel('상: 주 6회 이상 또는 고강도'), findsOneWidget);
  });

  testWidgets('#3 목록·순서 버튼은 본문 굵은 글씨 크기', (tester) async {
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 3)], atHome: false);
    addTearDown(() => demo.session = null);
    await open(tester, 1.0, Routes.session);
    final style = DefaultTextStyle.of(tester.element(findText('목록·순서'))).style;
    expect(style.fontSize, AppText.bodyStrong.fontSize);
    expect(style.fontWeight, AppText.bodyStrong.fontWeight);
  });

  testWidgets('#4 글씨 2배에서 식단 사진 상자 아이콘도 커진다', (tester) async {
    await open(tester, 2.0, Routes.mealPost);
    expect(tester.takeException(), isNull);
    final icon = tester.widget<Icon>(find.descendant(of: find.byType(MealPhotoBox), matching: find.byType(Icon)));
    expect(icon.size, 40);
  });

  testWidgets('12/05 #1 글씨 2배에서 AI 칼로리 문장은 세 줄 이하이고 고치기는 아래', (tester) async {
    demo.mealPosts.insert(0, const MealPost('오늘 점심', '비빔밥', '좋아요', isToday: true, kcal: 520));
    addTearDown(() => demo.mealPosts.removeAt(0));
    await open(tester, 2.0, Routes.mealReply, arguments: const MealReplyArgs(0));
    final text = findText('약 520 kcal로 계산했어요(AI 추정)');
    await tester.ensureVisible(text);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final line = tester.getRect(text);
    final fix = tester.getRect(findText('고치기'));
    // 테스트 글꼴은 실제보다 넓어서, 한 줄 높이의 3.5배 미만(세 줄 이하)이면 넓은 칸을 쓴 것
    expect(line.height, lessThan(fix.height * 3.5));
    expect(fix.top, greaterThanOrEqualTo(line.bottom - 1));
  });
}
