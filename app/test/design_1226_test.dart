import 'package:fitness_app/data/mock_data.dart';
import 'package:fitness_app/screens/logbook/member_manage.dart';
import 'package:fitness_app/data/mock_stats.dart';
import 'package:fitness_app/screens/logbook/pt_left.dart';
import 'package:fitness_app/logic/pt_booking.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:fitness_app/widgets/pt_cards.dart';
import 'package:fitness_app/screens/onboarding/generate.dart';
import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finders.dart';

/// 디자인 리뷰 12/26
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    demo.logout();
    demo.switchRole('trainer');
  });
  tearDown(() => demo.logout());

  Future<void> show(WidgetTester tester, Widget child, {double scale = 2, bool page = false}) async {
    tester.view.physicalSize = const Size(360, 5000);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: Scaffold(body: page ? child : SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: child)))));
    await tester.pumpAndSettle();
  }

  testWidgets('#1 큰 글씨에서도 초대 코드는 한 줄이고 복사 버튼은 아래에 있다', (tester) async {
    final before = [...demo.inviteCodes];
    demo.inviteCodes
      ..clear()
      ..add(const InviteCode('화요일 오전반', '482913'));
    addTearDown(() => demo.inviteCodes
      ..clear()
      ..addAll(before));
    demo.trainerView = '회원·일지';
    await show(tester, const MemberManageTab(), page: true);
    final code = tester.getRect(findText('482913'));
    final one = TextPainter(text: TextSpan(text: '4', style: AppText.bigNumber), textDirection: TextDirection.ltr, textScaler: const TextScaler.linear(2))..layout();
    expect(code.height, lessThan(one.height * 1.5));
    expect(tester.getRect(findText('복사')).top, greaterThanOrEqualTo(code.bottom));
  });

  test('#2 예시 기록은 달력의 운동한 날과 몸 정보에 맞는다', () {
    final today = demo.today;
    for (final r in exampleHistory(today).reversed.take(4)) {
      expect(recentDoneDaysAgo, contains(DateTime.utc(today.year, today.month, today.day).difference(DateTime.utc(r.day.year, r.day.month, r.day.day)).inDays));
    }
    expect(exampleWeightLogs(today).last.kg, 72);
  });

  testWidgets('#4 남은 PT 횟수는 이름 아래 줄에 나온다', (tester) async {
    demo.ptLeft['김지아'] = 6;
    await show(tester, const PtLeftList(), scale: 1);
    expect(findText('김지아'), findsOneWidget);
    expect(findTextContaining('6회 남음'), findsOneWidget);
    expect(tester.getRect(findTextContaining('6회 남음')).top, greaterThanOrEqualTo(tester.getRect(findText('김지아')).bottom - 1));
  });

  testWidgets('#5 신청이 3건이면 두 사람을 한 줄씩, 나머지는 건수로', (tester) async {
    final before = [...demo.ptBookings];
    addTearDown(() => demo.ptBookings
      ..clear()
      ..addAll(before));
    final now = DateTime.now();
    demo.ptBookings
      ..clear()
      ..addAll([for (final (i, m) in members.indexed) PtBooking(member: m, start: DateTime(now.year, now.month, now.day + 5 + i, 18), requestedAt: now)]);
    await show(tester, PtWaitingCard(onTap: () {}), scale: 1);
    final text = tester.widget<HighlightCard>(find.byType(HighlightCard)).subtitle.split('\n');
    expect(text, hasLength(3));
    expect(text.last, '외 1건');
  });

  testWidgets('#6 지금과 원하는 강도가 같으면 하나만 보인다', (tester) async {
    demo.switchRole('user');
    final before = (demo.currentIntensity, demo.desiredIntensity);
    addTearDown(() {
      demo.currentIntensity = before.$1;
      demo.desiredIntensity = before.$2;
    });
    demo.currentIntensity = demo.desiredIntensity = '중';
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: const GenerateScreen()));
    await tester.pumpAndSettle();
    expect(findText('운동 강도 중'), findsOneWidget);
    expect(findText('식단·운동 루틴 만들기'), findsOneWidget);
  });
}
