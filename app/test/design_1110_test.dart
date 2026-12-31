import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/screens/meal.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/workout_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 11/10: 폭 360px, 큰 글씨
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

  Finder page() => find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

  testWidgets('디자인 리뷰 12/02-2 #1 글씨 2배에서 근육량 칸이 한 줄을 다 쓰고 잘 모르겠음은 아래 줄', (tester) async {
    await open(tester, 2.0, Routes.body);
    final field = find.widgetWithText(TextFormField, '근육량 (kg, 선택)');
    await tester.scrollUntilVisible(field, 200, scrollable: page());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final chip = tester.getRect(findText('잘 모르겠음').first);
    final box = tester.getRect(field);
    expect(chip.top, greaterThanOrEqualTo(box.bottom - 1), reason: '칩이 칸 아래');
    expect(box.width, greaterThan(300), reason: '칸이 한 줄을 다 씀');
  });

  // 디자인 리뷰 12/02 #1·#2: 글씨 2배에서 줄 이름이 한 글자씩 쪼개지지 않는다 (한 줄이면 폭이 높이보다 크다)
  // 1차 일반 회원은 '연속 기록 · 배지' 줄 대신 내 기록 탭이 있어 PT 회원으로 본다 (리뷰 12/10 #2)
  for (final (tab, label, role) in [(4, '연속 기록 · 배지', 'member'), (1, '합계', 'user')]) {
    testWidgets('디자인 리뷰 12/02 글씨 2배에서 \'$label\'이 한 줄로 보인다', (tester) async {
      demo.switchRole(role);
      demo.update(() => demo.tab = tab);
      await open(tester, 2.0, Routes.main);
      await tester.scrollUntilVisible(findText(label), 200, scrollable: page());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final size = tester.getSize(findText(label));
      expect(size.width, greaterThan(size.height), reason: '$label이 한 줄');
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('#1 글씨 $scale배에서 세트 추가·삭제 버튼 높이가 같다', (tester) async {
      demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 3)], atHome: false);
      addTearDown(() => demo.session = null);
      await open(tester, scale, Routes.session);
      await tester.scrollUntilVisible(findText('세트 삭제'), 200, scrollable: page());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final del = tester.getRect(find.ancestor(of: findText('세트 삭제'), matching: find.byType(FilledButton)));
      final add = tester.getRect(find.ancestor(of: findText('+ 세트 추가'), matching: find.byType(FilledButton)));
      expect(del.height, add.height);
      if (scale >= 1.6) {
        expect(add.bottom, lessThanOrEqualTo(del.top), reason: '큰 글씨에서는 추가가 위, 삭제가 아래');
      } else {
        expect(del.right, lessThan(add.left));
        expect(add.width, greaterThan(del.width));
      }
    });
  }
  testWidgets('디자인 리뷰 11/30 #1 글씨 2배에서 운동 순서 시트 제목이 한 줄이고 목록 시작선이 제목과 같다', (tester) async {
    demo.session = WorkoutSession([SessionExercise('벤치프레스', '8~12개', 3), SessionExercise('바벨 스쿼트', '8~12개', 3)], atHome: false);
    addTearDown(() => demo.session = null);
    await open(tester, 2.0, Routes.session);
    await tester.tap(findText('목록·순서'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final title = tester.getRect(findText('오늘 운동 순서'));
    final tile = tester.getRect(find.byType(ListTile).first);
    final thumbLeft = tester.getRect(find.descendant(of: find.byType(ListTile).first, matching: find.byType(ExerciseThumb))).left;
    expect(title.height, lessThan(80), reason: '제목이 한 줄');
    expect(thumbLeft - tile.left, closeTo(title.left - tile.left, 1));
  });

  testWidgets('리뷰 11/11 #6 결과가 없으면 검색·필터를 한 번에 지운다', (tester) async {
    await open(tester, 1.0, Routes.exercisePick, arguments: 3);
    await tester.enterText(find.byType(TextField).first, '없는운동이름');
    await tester.pumpAndSettle();
    expect(find.byTooltip('검색어 지우기'), findsOneWidget);
    await tester.scrollUntilVisible(findText('검색·필터 지우기'), 200, scrollable: page());
    await tester.tap(findText('검색·필터 지우기'));
    await tester.pumpAndSettle();
    expect(findText('검색·필터 지우기'), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, '');
  });

  testWidgets('디자인 리뷰 11/13 #1 큰 글씨와 키보드에서 칼로리 칸을 비워도 그리기 오류가 없다', (tester) async {
    demo.mealPosts.insert(0, const MealPost('오늘 점심', '비빔밥', '좋아요', isToday: true, kcal: 620));
    await open(tester, 2.0, Routes.mealReply, arguments: const MealReplyArgs(0));
    await tester.scrollUntilVisible(findText('고치기'), 200, scrollable: page());
    // 아래 '확인' 버튼 띠에 가려지지 않게 끝까지 올린다
    await tester.ensureVisible(findText('고치기'));
    await tester.pumpAndSettle();
    await tester.tap(findText('고치기'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 290 * 3);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, '');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.3, 2.0]) {
    testWidgets('디자인 리뷰 11/13 #3 글씨 $scale배에서 응원 스탬프 버튼 높이가 같다', (tester) async {
      demo.switchRole('trainer');
      await open(tester, scale, Routes.logWrite, arguments: '김지아');
      await tester.scrollUntilVisible(findText('꾸준해요'), 200, scrollable: page());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      double h(String t) => tester.getSize(find.ancestor(of: findText(t), matching: find.byType(Material)).first).height;
      expect(h('참 잘했어요'), h('꾸준해요'));
      expect(h('꾸준해요'), h('자세 좋아요'));
    });
  }
}
