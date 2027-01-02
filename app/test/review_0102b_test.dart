import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/logic/pt_booking.dart';
import 'package:fitness_app/logic/pt_routine.dart';
import 'package:fitness_app/main.dart';
import 'package:fitness_app/routes.dart';
import 'package:fitness_app/screens/logbook/log_write.dart';
import 'package:fitness_app/screens/logbook/member_manage.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 사용자 관점 리뷰 01/02 두 번째와 디자인 리뷰 01/02
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.clearAccountData();
  });
  tearDown(() => demo.clearAccountData());

  Future<void> open(WidgetTester tester, String role, {double scale = 1}) async {
    tester.platformDispatcher
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true)
      ..textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 860);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FitnessApp());
    demo.switchRole(role);
    demoNavigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.main, (_) => false);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('#1 회원이 확정 수업을 취소하면 선생님 홈에 나오고, 확인하면 사라진다', (tester) async {
    for (final scale in [1.0, 2.0]) {
      demo.clearAccountData();
      await open(tester, 'member', scale: scale);
      demo.openPtTab('수업 예약');
      await tester.pumpAndSettle();
      await tap(tester, findText('수업 취소').first);
      await tap(tester, findText('취소하기'));
      demo.switchRole('trainer');
      await tester.pumpAndSettle();
      expect(findText('김지아 님이 수업을 취소했어요'), findsOneWidget);
      await tap(tester, findText('확인'));
      expect(findText('김지아 님이 수업을 취소했어요'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets("#2 거절된 신청은 홈과 '내 예약'에 나오고, 확인하면 지난 기록으로 간다", (tester) async {
    await open(tester, 'member');
    final b = PtBooking(
        member: demo.memberName, start: ptDay(DateTime.now()).add(const Duration(days: 5, hours: 19)), requestedAt: DateTime.now(), status: PtStatus.rejected);
    demo.update(() => demo.ptBookings.add(b));
    await tester.pumpAndSettle();
    final text = '${ptWhen(b.start)} 신청이 거절됐어요';
    expect(findText(text), findsOneWidget);
    await tap(tester, findText(text));
    expect(findText(text), findsOneWidget);
    expect(findText('지난 기록'), findsNothing);
    await tap(tester, findText('확인'));
    expect(findText(text), findsNothing);
    expect(findText('지난 기록'), findsOneWidget);
  });

  test('#2 답이 없어 취소된 신청은 시간이 지나면 저절로 빠진다', () {
    final now = DateTime.now();
    final b = PtBooking(member: '김지아', start: now.add(const Duration(hours: 30)), requestedAt: now.subtract(const Duration(hours: 6)));
    demo.ptBookings.add(b);
    expect(ptMissText(b, now).$1, endsWith('답이 없어 취소됐어요'));
    expect(demo.ptMissedAhead('김지아', now), [b]);
    expect(demo.ptMissedAhead('김지아', now.add(const Duration(hours: 31))), isEmpty);
  });

  testWidgets('#3 연결이 끊겨도 받은 개인운동을 볼 수 있다', (tester) async {
    await open(tester, 'member');
    final week = routineWeek(next: false);
    demo.sentRoutines[demo.memberName] = {
      week: PtRoutine(week: week, days: const [], notice: '받은 루틴 공지'),
    };
    addTearDown(demo.sentRoutines.clear);
    demo.update(() {
      demo.role = 'user';
      demo.ptEnded = true;
      demo.tab = 3;
    });
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(findText('받은 루틴 공지'), 300, scrollable: find.byType(Scrollable).hitTestable().first);
    expect(findText('받은 개인운동'), findsOneWidget);
  });

  testWidgets('#4 쓰던 미션은 회원별로 남고, 보내면 비워진다', (tester) async {
    await open(tester, 'trainer');
    demo.openTrainerTab('회원·일지');
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextFormField, '예: 이번 주 운동 3회 + 단백질 챙기기');
    await tester.scrollUntilVisible(field, 300, scrollable: find.byType(Scrollable).hitTestable().first);
    await tester.enterText(field, '물 마시기');
    demo.update(() => demo.tab = 0);
    await tester.pumpAndSettle();
    demo.openTrainerTab('회원·일지');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(findText('물 마시기'), 300, scrollable: find.byType(Scrollable).hitTestable().first);
    demo.update(() => demo.missionMember = '이도현');
    await tester.pumpAndSettle();
    expect(findText('물 마시기'), findsNothing);
    demo.update(() => demo.missionMember = '김지아');
    await tester.pumpAndSettle();
    await tap(tester, findText('김지아 회원님 미션 바꾸기').evaluate().isEmpty ? findText('김지아 회원님께 보내기') : findText('김지아 회원님 미션 바꾸기'));
    if (findText('바꾸기').evaluate().isNotEmpty) await tap(tester, findText('바꾸기'));
    expect(demo.missions['김지아'], '물 마시기');
    expect(demo.missionDrafts, isEmpty);
    expect(find.widgetWithText(EditableText, '물 마시기'), findsNothing);
  });

  testWidgets("#5 '신청 취소'는 먼저 묻는다", (tester) async {
    await open(tester, 'member');
    final b = PtBooking(member: demo.memberName, start: ptDay(DateTime.now()).add(const Duration(days: 5, hours: 19)), requestedAt: DateTime.now());
    demo.ptBookings.add(b);
    demo.openPtTab('수업 예약');
    await tester.pumpAndSettle();
    await tap(tester, findText('신청 취소'));
    expect(findText('${ptWhen(b.start)} 신청을 취소할까요?'), findsOneWidget);
    await tap(tester, findText('그대로 두기'));
    expect(b.status, PtStatus.requested);
    await tap(tester, findText('신청 취소'));
    await tap(tester, findText('신청 취소').last);
    expect(b.status, PtStatus.cancelled);
  });

  testWidgets('디자인 #1 #2 보낸 일지는 최신이 위, 5개까지만 보이고 큰 글씨에서도 제목이 한 줄이다', (tester) async {
    await open(tester, 'trainer', scale: 2);
    demo.sentLogs['이도현'] = [for (var d = 1; d <= 6; d++) WorkoutLog('12월 $d일', '등', const [], const [], '', stamps.first)];
    showMemberSheet(demoNavigatorKey.currentContext!, '이도현');
    await tester.pumpAndSettle();
    expect(findText('12월 1일 · 등'), findsNothing);
    expect(tester.getTopLeft(findText('12월 6일 · 등')).dy, lessThan(tester.getTopLeft(findText('12월 5일 · 등')).dy));
    expect(tester.getSize(findText('12월 6일 · 등')).height, lessThan(50));
    expect(tester.getTopRight(findText('지우기').first).dx, greaterThan(300));
    await tap(tester, findText('이전 일지 더 보기'));
    expect(findText('12월 1일 · 등'), findsOneWidget);
    expect(demo.sentLogs['이도현']!.first.date, '12월 1일');
  });

  testWidgets('디자인 #3 #4 고칠 때 제목이 다르고, 큰 글씨에서 선생님 탭이 한 줄이다', (tester) async {
    await open(tester, 'trainer', scale: 2);
    demo.openTrainerTab('회원·일지');
    await tester.pumpAndSettle();
    expect(tester.getSize(findText('수업 일정')).height, tester.getSize(findText('회원·일지')).height);
    final log = WorkoutLog('12월 5일', '등', const [], const [], '', stamps.first);
    demo.sentLogs['이도현'] = [log];
    demoNavigatorKey.currentState!.pushNamed(Routes.logWrite, arguments: LogEditArgs('이도현', log));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '일지 고치기'), findsOneWidget);
    expect(findText('날짜를 바꾸면 출석 도장도 옮겨져요'), findsOneWidget);
  });
}
