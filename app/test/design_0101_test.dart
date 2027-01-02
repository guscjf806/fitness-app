import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/screens/meal_reply.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 01/01
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> start(WidgetTester tester, Widget app, {double scale = 1}) async {
    tester.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true)
      ..textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 860);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app);
  }

  Future<void> open(WidgetTester tester, {double scale = 1}) async {
    await start(tester, const FitnessApp(), scale: scale);
    demo.switchRole('user');
    demoNavigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.main, (_) => false);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 큰 글씨에서 고른 요일 칩이 화면 안에 있고, 세로 화면은 그대로다', (tester) async {
    const names = ['월', '화', '수', '목', '금', '토', '일'];
    for (final scale in [1.3, 1.6, 2.0]) {
      var day = 6;
      late StateSetter set;
      final page = ScrollController(initialScrollOffset: 50);
      await start(
        tester,
        MaterialApp(
          key: ValueKey(scale),
          theme: AppTheme.light,
          home: Scaffold(
            body: StatefulBuilder(builder: (_, s) {
              set = s;
              return ListView(controller: page, children: [
                const SizedBox(height: 100),
                DayChips(labels: names, selected: day, today: 6, onSelect: (i) => s(() => day = i)),
                const SizedBox(height: 2000),
              ]);
            }),
          ),
        ),
        scale: scale,
      );
      await tester.pumpAndSettle();
      void seen() {
        final chip = tester.getRect(find.widgetWithText(ChoiceChip, names[day]));
        expect(chip.left >= 0 && chip.right <= 360, isTrue, reason: '$scale배 ${names[day]} $chip');
        expect(page.offset, 50);
      }

      seen();
      for (final next in [0, 5, 2]) {
        set(() => day = next);
        await tester.pumpAndSettle();
        seen();
      }
      page.dispose();
    }
  });

  testWidgets('#3 접는 줄 제목은 본문과 같은 14이고 글자 사이가 벌어지지 않는다', (tester) async {
    await start(tester, MaterialApp(theme: AppTheme.light, home: const Scaffold(body: FoldTile(title: Text('제목'), children: [Text('내용')]))));
    final style = tester.widget<RichText>(find.descendant(of: find.text('제목'), matching: find.byType(RichText))).text.style!;
    expect((style.fontSize, style.fontFamily, style.letterSpacing ?? 0), (14, AppText.fontFamily, 0));
  });

  testWidgets("#4 목록에서 연 답변에는 안내가 없고 '확인'은 있다", (tester) async {
    await open(tester);
    demoNavigatorKey.currentState!.pushNamed(Routes.mealReply, arguments: const MealReplyArgs(0));
    await tester.pumpAndSettle();
    expect(findTextContaining('남아 있어요'), findsOneWidget);
    await tester.tap(findText('확인'));
    await tester.pumpAndSettle();
    demo.update(() => demo.tab = 1);
    addTearDown(() => demo.tab = 0);
    await tester.pumpAndSettle();
    final post = findText(demo.mealPosts.first.date);
    await tester.scrollUntilVisible(post, 300, scrollable: find.byType(Scrollable).hitTestable().first);
    await tester.ensureVisible(post);
    await tester.pumpAndSettle();
    await tester.tap(post);
    await tester.pumpAndSettle();
    expect(findText('확인'), findsOneWidget);
    expect(findTextContaining('남아 있어요'), findsNothing);
  });

  testWidgets("#6 큰 글씨에서는 '최장'이 연속 기록 아래에 있다", (tester) async {
    for (final scale in [1.0, 2.0]) {
      await open(tester, scale: scale);
      demo.update(() => demo.tab = 3);
      addTearDown(() => demo.tab = 0);
      await tester.pumpAndSettle();
      final streak = tester.getRect(findText('연속 ${demo.streak}일').first), longest = tester.getRect(findText('최장 ${demo.longestStreak}일'));
      expect(longest.top >= streak.bottom, scale == 2, reason: '$scale배');
    }
  });
}
