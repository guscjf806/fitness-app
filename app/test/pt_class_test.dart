import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/logic/pt_class.dart';
import 'package:fitness_app/logic/pt_routine.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/services/pt_writer_service.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 선생님만 보는 수업루틴 (사용자 요청 2026-12-29). 오늘은 12월 7일 월요일
void main() {
  LogItem item(String name, String kg, int reps, {bool linked = false, bool perSide = false}) =>
      LogItem.of(name, [LogSet(kg: kg, reps: reps, sets: 3, perSide: perSide)], linked: linked);
  WorkoutLog log(String date, List<LogItem> items) => WorkoutLog(date, '수업', items, const [], '', stamps.first);

  // 최근이 앞
  final logs = [
    log('12월 5일', [item('시티드 로우', '40', 20), item('덤벨 숄더 프레스', '4', 20)]),
    log('12월 1일', [item('레그 프레스', '100', 20)]),
    log('11월 20일', [
      item('벤치프레스', '7.5', 10, perSide: true), item('덤벨 컬', '5', 15, linked: true),
      item('랫 풀다운', '30', 20), item('스쿼트', '40', 15), item('펙 덱 플라이', '7.5', 20), item('레그 컬', '20', 15), item('비밀 운동', '10', 12),
    ]),
  ];
  final date = DateTime(2026, 12, 9);
  ClassInput input({int before = 0, bool rehab = false, bool tie = false, String? part = '고루', Set<String> pains = const {}, String note = '', PtRoutine? weekly, List<WorkoutLog>? from}) => ClassInput.of(
      member: '김지아', logs: from ?? logs, prefs: RoutinePrefs()..pains.addAll(pains), date: date, weekly: weekly,
      mine: ClassPrefs()
        ..before = before
        ..rehab = rehab
        ..tie = tie
        ..part = part == null ? null : (day: date, name: part)
        ..note = note);
  int id(ClassInput i, String name) => i.pool.indexWhere((x) => x.name == name);
  Map<String, dynamic> plan(List<List<int>> groups, {List<int> push = const []}) => {'groups': groups, 'push': push, 'reason': '이유'};

  group('계산', () {
    test('횟수에 따라 짜는 방법이 바뀐다', () {
      expect([for (final n in [1, 10, 11, 20, 21]) ClassStage.of(n, rehab: false)],
          [ClassStage.first, ClassStage.first, ClassStage.mix, ClassStage.mix, ClassStage.grow]);
      expect(ClassStage.of(30, rehab: true), ClassStage.rehab);
      expect(input().nth, 4);
      expect((input().request['newMin'], input().request['newMax']), (4, 6));
      expect((input(before: 10).request['newMin'], input(before: 10).request['newMax']), (2, 3));
      expect(input(before: 30).request['newMax'], 1);
    });

    test('지난 수업과 이번 주 개인운동에 있는 것은 빼고, 모자랄 때만 다시 넣는다', () {
      final weekly = PtRoutine(week: DateTime(2026, 12, 7), days: [RoutineDay(DateTime(2026, 12, 8), [item('랫 풀다운', '30', 20)])]);
      final names = [for (final x in input(before: 30, weekly: weekly).pool) if (!x.isNew) x.name];
      expect(names, isNot(anyOf(contains('시티드 로우'), contains('랫 풀다운'))));
      expect(names, containsAll(['벤치프레스', '스쿼트']));
      // 배운 운동이 지난 수업 것뿐이면 다시 쓴다
      final few = input(before: 30, from: [log('12월 5일', [item('시티드 로우', '40', 20)])]);
      expect([for (final x in few.pool) if (!x.isNew) x.name], ['시티드 로우']);
      expect((few.request['exercises'] as List).first['again'], '지난 수업에서 함');
      expect(few.request['newMax'], 3);
    });

    test('일지가 없는 첫 수업도 짤 수 있고, 밴드와 점프 운동은 새로 넣지 않는다', () {
      final i = input(from: const []);
      expect(i.nth, 1);
      expect(i.pool.length, greaterThan(20));
      expect(i.pool.every((x) => x.isNew && !x.name.contains('밴드') && !x.name.contains('점프')), isTrue);
    });

    test('불편한 부위 운동은 새 운동에서도 빼고, 이름·무게·부위는 보내지 않는다', () {
      final i = input(before: 30, pains: {'무릎'}, note: '김지아님은 하체 두 개');
      expect(i.pool.map((x) => x.name), isNot(anyOf(contains('스쿼트'), contains('레그 익스텐션'), contains('비밀 운동'))));
      final sent = i.request.toString().replaceAll('무릎 푸시업', ''); // 운동 이름에 든 말은 괜찮다
      for (final secret in ['김지아', '무릎', '7.5', '키로', '100']) {
        expect(sent, isNot(contains(secret)));
      }
      expect(i.build(plan([[0]])).checks.last, contains('불편한 부위(무릎)'));
    });

    test('수업 부위는 개인운동 루틴에서 짐작한 것, 없으면 지난 수업 다음 순서', () {
      expect(input(part: null).partName, '가슴+팔');
      final weekly = PtRoutine(week: DateTime(2026, 12, 7), days: const [], classParts: {date: ['하체', '어깨']});
      expect(input(part: null, weekly: weekly).partName, '하체+어깨');
      expect(input(part: '등+어깨', weekly: weekly).partName, '등+어깨');
    });
  });

  group('AI 답 검사', () {
    test('세트 수 없이 최고 기록으로 쓰고, 새 종목은 (신규), 배운 조합만 묶는다', () {
      final i = input(before: 12);
      final r = i.build(plan([
        [id(i, '벤치프레스'), id(i, '덤벨 컬')], [id(i, '랫 풀다운'), id(i, '레그 컬')], [id(i, '레그 익스텐션')], [id(i, '벤치프레스')], [999],
      ]));
      expect(classLines(r.items), ['벤치프레스 한쪽 7.5키로 10개 + 덤벨 컬 5키로 15개 (슈퍼세트)', '랫 풀다운 30키로 20개', '레그 컬 20키로 15개', '레그 익스텐션 (신규)']);
      expect(classText('회원C', r), startsWith('회원C님 수업루틴 (12/9 수)\n1. 벤치프레스'));
      // 묶음 앞 종목을 빼면 뒤 종목이 다른 데 붙지 않는다
      expect(r.replace(0, null).items.first.linked, isFalse);
      expect(r.replace(0, i.itemOf('티바 로우')).items[1].linked, isTrue);
    });

    test('1~10회는 묶지 않고, 부탁하면 안 배운 조합도 묶고 알린다', () {
      List<List<int>> groups(ClassInput i) => [[id(i, '벤치프레스'), id(i, '덤벨 컬')], [id(i, '랫 풀다운'), id(i, '레그 컬')]];
      final first = input();
      expect(first.build(plan(groups(first))).items.any((x) => x.linked), isFalse);
      final tie = input(tie: true);
      final r = tie.build(plan(groups(tie)));
      expect(r.items.where((x) => x.linked).length, 2);
      expect(r.checks.where((c) => c.startsWith('처음 묶는')), ['처음 묶는 조합이에요. 기구 사이가 가까운지 봐 주세요: 랫 풀다운 + 레그 컬']);
    });

    test('기록 올리기는 21회째부터, 배운 운동에만', () {
      final i = input(before: 30);
      final bench = id(i, '벤치프레스'), fresh = i.pool.indexWhere((x) => x.isNew);
      expect(i.build(plan([[bench], [fresh]], push: [bench, fresh])).items.map((x) => x.push), [true, false]);
      final mix = input(before: 12);
      expect(mix.build(plan([[id(mix, '벤치프레스')]], push: [id(mix, '벤치프레스')])).items.single.push, isFalse);
      expect(() => i.build(plan([])), throwsFormatException);
    });
  });

  group('화면', () {
    final real = writeClassRoutine;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      demo.switchRole('trainer');
      demo.sentLogs.clear();
      demo.resetRoutines();
      writeClassRoutine = (req) async => {'groups': [[0], [1], [2], [3], [4]], 'push': [], 'reason': '지난 수업과 겹치지 않게 짰어요\n- 새 운동: 처음 넣었어요'};
    });
    tearDown(() => writeClassRoutine = real);

    Future<void> open(WidgetTester tester, {double scale = 1}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await tester.pumpWidget(const FitnessApp());
      await tester.pumpAndSettle();
      demoNavigatorKey.currentState!.pushNamed(Routes.classWrite);
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      ScaffoldMessenger.maybeOf(tester.element(find.byType(Scaffold).last))?.removeCurrentSnackBar();
      await tester.pumpAndSettle();
      if (f.evaluate().isEmpty) {
        final page = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;
        await tester.scrollUntilVisible(f, 200, scrollable: page);
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(f.first);
      await tester.pumpAndSettle();
      await tester.tap(f.first);
      await tester.pumpAndSettle();
    }

    testWidgets('일지가 없는 회원도 짜고, 고치고, 복사한다. 보내기는 없다', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await open(tester);
      await tap(tester, find.widgetWithText(ChoiceChip, '박서연'));
      await tester.enterText(find.descendant(of: find.byKey(const ValueKey('count-박서연')), matching: find.byType(EditableText)), '15');
      await tester.pumpAndSettle();
      expect(findTextContaining('이번이 16회째예요'), findsOneWidget);
      await tap(tester, findText('박서연 회원님 수업루틴 짜기'));
      expect(demo.classRoutines['박서연']!.items.length, 5);
      await tap(tester, findTextContaining('(신규)'));
      await tester.enterText(find.byType(TextField).at(find.byType(TextField).evaluate().length - 2), '티바로우');
      await tester.enterText(find.byType(TextField).last, '2.5키로 20개');
      await tap(tester, findText('바꾸기'));
      expect(demo.classRoutines['박서연']!.items.first.dose, '2.5키로 20개');
      await tap(tester, findText('글로 복사'));
      expect(copied, contains('1. 티바로우 2.5키로 20개 (신규)'));
      expect(findTextContaining('보내기'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('실패하면 이유를 알리고 다시 누를 수 있다', (tester) async {
      await open(tester);
      await tap(tester, find.widgetWithText(ChoiceChip, '김지아'));
      writeClassRoutine = (_) async => throw const PtWriterException('AI가 지금 바빠요. 잠시 뒤 다시 눌러 주세요');
      await tap(tester, findText('김지아 회원님 수업루틴 짜기'));
      expect(findText('AI가 지금 바빠요. 잠시 뒤 다시 눌러 주세요'), findsOneWidget);
      expect(findText('김지아 회원님 수업루틴 짜기'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('글씨 $scale배에서 넘치지 않는다', (tester) async {
        await open(tester, scale: scale);
        await tap(tester, find.widgetWithText(ChoiceChip, '김지아'));
        await tap(tester, findText('김지아 회원님 수업루틴 짜기'));
        await tap(tester, findText('+ 운동 추가'));
        expect(findText('넣기'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
