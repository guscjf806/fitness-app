import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../data/food_calories.dart';
import '../data/mock_data.dart';
import '../data/mock_data.dart' as mock show dateOverride;
import '../data/mock_stats.dart';
import '../logic/format.dart';
import '../logic/intensity.dart';
import '../logic/meal_cost.dart';
import '../logic/pt_booking.dart';
import '../logic/pt_class.dart';
import '../logic/pt_routine.dart';
import '../logic/routine.dart';
import '../logic/tdee.dart';
import '../routes.dart';
import '../screens/logbook/log_write_model.dart';
import '../services/auth_service.dart';
import 'workout_session.dart';

final demoNavigatorKey = GlobalKey<NavigatorState>();

/// 목업 전용 앱 상태. 서버 없이 화면 흐름을 확인하려고 쓴다.
/// 몸 정보와 조건은 이 기기에만 저장한다 (게스트도 다시 열면 이어서 쓸 수 있게).
final demo = DemoState();

class WeightLog {
  const WeightLog(this.day, this.kg);
  final DateTime day;
  final double kg;

  /// '12월 24일'
  String get date => formatMonthDay(day);

  /// 예전에는 '12월 24일'로만 저장했다. 오늘을 넘지 않는 가장 가까운 해로 읽는다
  static WeightLog? parse(String saved, DateTime today) {
    final [text, ...rest] = saved.split('|');
    final kg = rest.isEmpty ? null : double.tryParse(rest.last);
    var day = DateTime.tryParse(text);
    if (RegExp(r'^(\d+)월 (\d+)일$').firstMatch(text) case final m?) {
      final month = int.parse(m[1]!), date = int.parse(m[2]!);
      day = DateTime(today.year, month, date);
      if (day.isAfter(today)) day = DateTime(today.year - 1, month, date);
    }
    return kg == null || day == null ? null : WeightLog(day, kg);
  }
}

/// 식단표와 다르게 먹어 음식을 직접 넣은 끼니의 양 이름 (사용자 요청 2026-12-28)
const customAmount = '직접 입력';

/// 식단표 칼로리에 고른 먹은 양을 곱한 값 (디자인 리뷰 12/17 #4)
int amountKcal(int planKcal, String amount) => (planKcal * (AppConfig.mealAmountFactors[amount] ?? 1.0)).round();

class DemoState extends ChangeNotifier {
  /// guest(비회원) / user(일반) / member(PT 회원) / trainer(선생님)
  String role = 'guest';

  /// 선생님 계정이 회원 화면으로 보는 중인지. 앱을 다시 열어도 이어진다 (사용자 요청 2026-12-29)
  bool trainerSeesMember = false;

  /// 시작 화면을 지나 앱 안(하단 탭)에 들어왔는지. 다시 열 때 바로 탭으로 간다.
  bool entered = false;
  int tab = 0;
  bool continueToGenerate = false;

  /// 시작 화면의 'PT 코드가 있어요'로 로그인하러 간 경우. 로그인을 마치면 PT 코드 화면으로 이어 간다 (결정 d1203-1)
  bool continueToPtCode = false;

  /// 로그인 직후 동의 화면(S05-1)을 마쳤는지
  bool consented = false;

  /// 동의 화면을 마친 날. 내 정보 > 동의한 내용에 보여 준다 (리뷰 12/03 #2). 서버 동의 기록은 약관 검토 뒤에
  DateTime? consentedAt;

  /// 이 폰에서 동의를 마친 계정 id. 같은 계정으로 다시 로그인하면 동의를 다시 묻지 않는다.
  /// 로그아웃해도 지우지 않고, 계정을 지우면 뺀다. 서버 동의 기록은 약관 검토 뒤에 만든다 (결정 d1111-3)
  final Set<String> consentedAccounts = {};

  /// 선택 동의 '이벤트·혜택 알림'을 받는지. 실제 계정이면 계정별로 기억한다 (리뷰 11/12 #3)
  bool marketingOptIn = false;
  final Set<String> marketingAccounts = {};

  /// 못 먹는 음식·아픈 부위를 고친 뒤 아직 식단·루틴을 새로 만들지 않았는지 (결정 d1111-1)
  bool planOutdated = false;

  /// 이 계정으로 식단·루틴을 한 번이라도 만들었는지. 처음 한 번은 안 세고 다시 만들 때부터 횟수를 센다 (리뷰 11/13 #3, 결정 d1113-1)
  bool planMade = false;

  // S02 몸 정보. 적기 전에는 빈칸이고, 둘러보기 계산에는 예시 값(남·175·30·72)을 쓴다 (리뷰 12/26 #3)
  static const exampleBody = (sex: '남', height: '175', age: '30', weight: '72');
  String sex = '';
  String height = '';
  String age = '';
  String weight = '';
  String muscle = '';
  bool muscleUnknown = false;
  String bodyFat = '';
  bool bodyFatUnknown = false;

  /// 체지방 단위 'kg' 또는 '%' (결정 d1029-bodyfat-unit)
  String bodyFatUnit = 'kg';

  /// 계산에 쓰는 체지방량(kg). %로 적었으면 몸무게로 바꾼다
  double? get bodyFatKg {
    final v = double.tryParse(bodyFat);
    if (bodyFatUnknown || v == null) return null;
    return bodyFatUnit == '%' ? (double.tryParse(weight) ?? 72) * v / 100 : v;
  }
  String goal = '감량';

  /// 칼로리 결과(S04)를 한 번이라도 봤는지
  bool calorieCalculated = false;

  // S03 강도·조건
  String currentIntensity = '중';
  String desiredIntensity = '중';
  String place = '헬스장';
  /// 집에 있는 장비 (결정 d1027-home-gear). 비어 있으면 맨몸 운동만
  List<String> homeGear = [];
  String get homeGearText => homeGear.isEmpty ? '맨몸' : homeGear.join('·');
  String noise = '예';
  String minutes = '30분';
  String period = '일주일';

  // S03-2 식단·몸 상태 (기획서 B1)
  List<String> allergies = [];
  String allergyNote = '';
  List<String> painAreas = [];
  String daysPerWeek = '3일';

  // 식비 예산. 정하지 않았으면 null (결정 d1215-1)
  int? weeklyBudget;
  bool budgetSnack = true;

  // 운동·참여 기능
  /// 오늘 체크한 종목 이름. 순서로 기억하면 루틴이 바뀔 때 다른 운동이 체크된다 (리뷰 12/26 #4)
  final Set<String> checked = {};

  /// 체크한 것 중 지금 루틴에 있는 종목. 아픈 부위 등으로 빠진 종목은 세지 않는다
  Set<String> get checkedToday => checked.intersection({for (final x in todayWorkout.items) x.name});
  final List<String> addedExercises = [];

  /// 직접 추가한 운동 중 체크한 것 (리뷰 10/30 #2)
  final Set<String> checkedAdded = {};

  /// 진행 중인 운동 (S23 운동 진행)
  WorkoutSession? session;

  /// 오늘 '운동 완료'로 끝낸 운동. 되돌리거나 완료를 취소하면 세트 기록 그대로 다시 이어 간다 (리뷰 12/20 #1)
  WorkoutSession? finishedSession;

  /// 오늘 운동 완료. 하던 운동은 닫아서 다음 날 '어제 하던 운동'으로 또 묻지 않게 (리뷰 12/20 #1)
  void markWorkoutDone() {
    workoutDone = true;
    if (session == null || staleSession) return;
    _keepHistory(session!);
    finishedSession = session;
    session = null;
  }

  void unmarkWorkoutDone() {
    workoutDone = false;
    if (finishedSession case final s?) workoutHistory.remove(_day(s.startedAt));
    session ??= finishedSession;
    finishedSession = null;
  }

  /// 날짜별 운동 기록. 통계 그래프에 쓴다 (사용자 요청 2026-12-24)
  final Map<String, WorkoutRecord> workoutHistory = {};
  void _keepHistory(WorkoutSession s) {
    if (WorkoutRecord.of(s) case final r?) workoutHistory[_day(r.day)] = r;
  }

  /// 통계에 보여 줄 기록. 둘러보기는 예시를 보여 준다
  /// 완료한 날만 센다. 어제 완료를 취소하면 빠지고, 다시 표시하면 적어 둔 세트가 돌아온다 (리뷰 12/25 #1)
  List<WorkoutRecord> get shownHistory => isGuest
      ? exampleHistory(today)
      : [
          for (final r in workoutHistory.values)
            if (didWorkoutOn(r.day) || (workoutDone && _day(r.day) == _day(stateDay))) r,
        ];
  List<WeightLog> get shownWeightLogs => isGuest ? exampleWeightLogs(today) : weightLogs;
  bool workoutDone = false;
  bool restMode = false;

  /// 쉬기 모드를 켠 날. 최대 기간(AppConfig.restModeMaxDays)이 지나면 저절로 끈다 (리뷰 12/27 #2)
  DateTime? restModeFrom;

  /// 기간이 다 돼 저절로 꺼졌는지. 홈에서 알리고, 확인을 누르거나 다시 켜면 지운다
  bool restModeExpired = false;

  void setRestMode(bool on) => update(() {
        if (restMode && !on) {
          _skipRestedDays(today);
          _keepRestModeDays(today);
        }
        restMode = on;
        restModeFrom = on ? today : null;
        restModeExpired = false;
      });

  /// 쉰 날만큼 식단·루틴 기간의 시작을 뒤로 민다. 기간을 시작한 뒤에 쉰 날만 뺀다 (결정 d1227-2)
  void _skipRestedDays(DateTime end) {
    final rest = restModeFrom, plan = planPeriodFrom;
    if (rest == null || plan == null) return;
    final days = _daysBetween(rest.isAfter(plan) ? rest : plan, end);
    if (days > 0) planPeriodFrom = DateTime(plan.year, plan.month, plan.day + days);
  }

  /// 쉬기 모드가 끝나도 그동안 쉰 날이 연속 기록에서 빠지지 않게 남긴다
  void _keepRestModeDays(DateTime end) {
    final from = restModeFrom;
    if (from == null) return;
    for (var d = DateTime(from.year, from.month, from.day); d.isBefore(end); d = DateTime(d.year, d.month, d.day + 1)) {
      restModeDays.add(_day(d));
    }
  }

  static int _daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

  void _expireRestMode() {
    if (!restMode) return;
    final from = restModeFrom ??= today;
    final end = DateTime(from.year, from.month, from.day + AppConfig.restModeMaxDays);
    if (today.isBefore(end)) return;
    // 며칠 뒤에 앱을 열어도 쉬기 모드가 켜져 있던 날까지만 뺀다
    _skipRestedDays(end);
    _keepRestModeDays(end);
    restMode = false;
    restModeFrom = null;
    restModeExpired = true;
  }

  /// 종목별 지난번 무게 (결정 d1028-weight-prefill). 선생님이 정한 시작 무게는 운동 관리 페이지를 반영할 때 더한다
  final Map<String, String> lastWeights = {};

  /// 지난번 로그인 방법 (결정 d1105-3). 로그아웃해도 남긴다
  String? lastLoginProvider;

  /// 찜한 운동 id. 앱을 다시 켜도 남는다 (결정 dd1104-favorite)
  final Set<String> favorites = {};

  /// 휴식이 끝날 때 짧은 알림음 (결정 d1028-rest-alert)
  bool restSound = true;

  /// 내 기록 통계의 몸무게 그래프를 숨겼는지. 다음에 열어도 그대로다 (결정 d1225-1)
  bool hideWeightChart = false;
  int freezesLeft = 1;
  bool firstLogSeen = false;
  final List<MealPost> mealPosts = [...initialMealPosts];
  List<WeightLog> weightLogs = [];

  // AI 사용 횟수 (목업 값)
  int aiUsed = 2;

  // PT
  final Map<String, String> missions = {'김지아': '이번 주 운동 3회 + 단백질 챙기기'};

  /// 미션을 보낸 날. 몇 주 지난 미션이 '이번 주'로 보이지 않게 함께 보여 준다 (리뷰 11/30 #2)
  final Map<String, DateTime> missionSentAt = {'김지아': todayDate};

  /// '11/29 보냄'
  String? missionSentText(String member) => switch (missionSentAt[member]) {
        final d? => '${d.month}/${d.day} 보냄',
        null => null,
      };

  /// 홈 미션 카드 제목. 보낸 지 7일이 지났으면 '이번 주'를 빼서 지난 미션이 이번 주 것으로 보이지 않게 (리뷰 12/05 #3)
  String missionTitle(String member, DateTime now) => switch (missionSentAt[member]) {
        final d? when now.difference(d).inDays >= 7 => '선생님이 준 미션',
        _ => '선생님이 준 이번 주 미션',
      };

  /// 쓰다 만 미션(회원별)과 초대 메모. 탭을 옮겨도 남고, 보내면 비운다 (리뷰 01/02-2 #4)
  final Map<String, String> missionDrafts = {};
  String inviteDraft = '';

  /// 회원 관리의 미션 칸에 미리 고를 회원 (리뷰 11/07 #6)
  String? missionMember;

  /// 홈의 미션 줄에서 왔으면 회원·일지 탭을 열 때 미션 카드로 바로 내린다. 쓰고 비운다 (리뷰 11/30 #3)
  bool missionScroll = false;

  /// 선생님이 연결을 끊은 회원 (결정 d1104-2, 목업)
  final Set<String> removedMembers = {};
  List<String> get activeMembers => [for (final m in members) if (!removedMembers.contains(m)) m];

  /// 회원이 PT 연결을 끊었는지. 받은 일지는 계속 볼 수 있다 (결정 d1104-1)
  bool ptEnded = false;

  /// 지금 로그인한 PT 회원 이름 (목업). 실제 연결 때는 계정 정보에서 가져온다 (리뷰 10/30 #7)
  String memberName = '김지아';

  /// PT 예약 연습용 화면의 데이터 (docs/PT예약_설계.md). 폰 메모리에만 두고 저장하지 않는다.
  /// 예약 기록은 개인정보라 서버 표는 약관 검토 뒤에 만든다
  List<PtBooking>? _ptBookings;
  List<PtBooking> get ptBookings => _ptBookings ??= seedPtBookings(DateTime.now(), memberName);

  /// 선생님이 열어 둔 수업 시각. 처음에는 일요일을 빼고 기본 시각을 연다
  Set<DateTime>? _ptOpenSlots;
  Set<DateTime> get ptOpenSlots => _ptOpenSlots ??= {
        for (var d = 0; d < AppConfig.ptBookingDays; d++)
          if (ptDay(DateTime.now()).add(Duration(days: d)).weekday != DateTime.sunday)
            for (final h in AppConfig.ptDefaultOpenHours) ptDay(DateTime.now()).add(Duration(days: d, hours: h)),
        // 급한 신청 예시가 들어간 칸
        for (final b in ptBookings) b.start,
      };

  /// PT 탭 안에서 고른 화면. 회원: '수업 예약' | '운동일지', 선생님 회원 관리: '수업 일정' | '회원·일지' (PT 탭 나누기, 결정 A)
  String ptView = '운동일지';
  String trainerView = '회원·일지';

  /// 회원별 남은 PT 횟수 (목업)
  final Map<String, int> ptLeft = {'김지아': 6, '이도현': 10, '박서연': 3};

  /// 그 시각 칸을 차지한 예약 (신청 중이거나 확정)
  PtBooking? ptBookingAt(DateTime start, DateTime now) =>
      ptBookings.where((b) => b.start == start && ptHoldsSlot(ptStatusAt(b, now))).firstOrNull;

  /// 그 회원에게 잡힌 수업 수: 앞으로의 신청·확정 + 지났지만 아직 처리하지 않은 확정 수업.
  /// 남은 횟수가 이보다 적어지지 않게 한다 (리뷰 11/22 #1)
  int ptBookedOf(String member, DateTime now) => ptBookings
      .where((b) =>
          b.member == member &&
          // 시간 바꾸기 신청은 원래 예약을 옮기는 것이라 따로 세지 않는다 (결정 d1122-2)
          b.replaces == null &&
          ((b.start.isAfter(now) && ptHoldsSlot(ptStatusAt(b, now))) || (b.status == PtStatus.approved && !b.start.isAfter(now))))
      .length;

  /// 연결 끊기 확인 창 맨 앞 줄. 수업이 남은 줄 모르고 끊지 않게 (리뷰 11/30 #1)
  String ptDisconnectLine(String member, DateTime now) => '남은 PT ${ptLeft[member] ?? 0}회 · 잡힌 수업 ${ptBookedOf(member, now)}개';

  /// 남은 PT가 얼마 안 남았는지 (1~2회). 0회는 따로 '재등록 문의'로 안내한다 (결정 d1121-2)
  bool ptLowOf(String member) {
    final left = ptLeft[member] ?? 0;
    return left > 0 && left <= AppConfig.ptLowLeft;
  }

  /// 선생님이 취소해서 회원에게 알릴 수업 (리뷰 11/23 #1). 수업 시간이 지나도 보강을 잡을 때까지 남긴다 (결정 d1126-1).
  /// 보강을 잡았으면 원래 수업 시간까지만, 보강 수업까지 취소됐으면 그 보강 쪽 알림이 이어받는다
  List<PtBooking> ptTrainerCancelledAhead(String member, DateTime now) => ptBookings
      .where((b) =>
          b.member == member &&
          b.status == PtStatus.trainerCancelled &&
          (b.start.isAfter(now) || (ptMakeupOf(b, now) == null && ptMakeupRedone(b, now) == null)))
      .toList()
    ..sort((a, b) => a.start.compareTo(b.start));

  /// 선생님이 취소한 수업에 보강을 이미 신청했거나 잡았는지 (결정 d1123-1)
  bool ptMakeupBooked(PtBooking cancelled, DateTime now) => ptMakeupOf(cancelled, now) != null;

  /// 그 수업의 살아 있는 보강 (신청 중·확정·완료). 없으면 null
  PtBooking? ptMakeupOf(PtBooking cancelled, DateTime now) => ptBookings
      .where((m) => m.makeupFor == cancelled && (ptHoldsSlot(ptStatusAt(m, now)) || m.status == PtStatus.done))
      .firstOrNull;

  /// 그 수업에 가장 최근에 낸 보강 신청 (상태 상관없이). 없으면 null (리뷰 11/26 #1)
  PtBooking? ptMakeupLatest(PtBooking cancelled) => ptBookings.where((m) => m.makeupFor == cancelled).lastOrNull;

  /// 선생님이 보강 수업까지 취소했으면 그 보강. 빠진 수업은 하나라 버튼은 새 취소 알림에만 둔다 (리뷰 11/26 #3)
  PtBooking? ptMakeupRedone(PtBooking cancelled, DateTime now) {
    final last = ptMakeupLatest(cancelled);
    // 보강 쪽 알림도 보강을 잡을 때까지 남으니 시간과 상관없이 넘긴다 (결정 d1126-1)
    return last != null && last.status == PtStatus.trainerCancelled ? last : null;
  }

  /// 가장 최근 보강이 거절되거나 답이 없어 정리됐으면 그 이유. 버튼이 왜 다시 생겼는지 알린다 (리뷰 11/26 #1)
  String? ptMakeupMissText(PtBooking cancelled, DateTime now) {
    final last = ptMakeupLatest(cancelled);
    if (last == null) return null;
    return switch (ptStatusAt(last, now)) {
      PtStatus.rejected || PtStatus.autoRejected => '보강 신청이 거절됐어요 · 다른 시간으로 다시 신청해 보세요',
      PtStatus.expired => '보강 신청에 답이 없어 정리됐어요 · 다른 시간으로 다시 신청해 보세요',
      _ => null,
    };
  }

  /// 선생님이 답해야 할 신청 (수업 시작 순). 홈·회원 관리·수업 일정이 같이 쓴다 (디자인 리뷰 11/20 #5)
  List<PtBooking> ptWaitingAt(DateTime now) =>
      ptBookings.where((b) => ptStatusAt(b, now) == PtStatus.requested).toList()..sort((a, b) => a.start.compareTo(b.start));

  /// 회원이 취소해서 선생님께 알릴 수업. [확인]을 누르면 빠진다 (리뷰 01/02-2 #1)
  List<PtBooking> get ptMemberCancelled =>
      ptBookings.where((b) => b.tellTrainer && !removedMembers.contains(b.member)).toList()..sort((a, b) => a.start.compareTo(b.start));

  /// 거절되거나 답이 없어 취소된 앞으로의 신청. [확인]을 누르거나 그 시간이 지나면 빠진다 (리뷰 01/02-2 #2)
  List<PtBooking> ptMissedAhead(String member, DateTime now) {
    final cancelled = ptTrainerCancelledAhead(member, now);
    return [
      for (final b in ptBookings)
        if (b.member == member &&
            !b.missSeen &&
            b.start.isAfter(now) &&
            const [PtStatus.rejected, PtStatus.autoRejected].contains(ptStatusAt(b, now)) &&
            // 보강은 '선생님이 취소했어요' 상자에서 이미 알린다
            !cancelled.contains(b.makeupFor))
          b,
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  /// 선생님 회원 관리 탭을 열고 위 칸(수업 일정 / 회원·일지)을 고른다
  void openTrainerTab(String view) => update(() {
        tab = 3;
        trainerView = view;
      });

  /// 홈 카드에서 눌러 PT 탭을 열 때 바로 보강 고르기를 시작할 수업. 예약 화면이 열리면 쓰고 비운다 (디자인 리뷰 11/24 #1)
  PtBooking? ptMakeupStart;

  /// 회원 PT 탭을 열고 위 칸(수업 예약 / 운동일지)을 고른다
  void openPtTab(String view) => update(() {
        tab = 3;
        ptView = view;
      });

  /// 잘못 눌렀을 때 바로 앞 상태(상태·차감·남은 횟수)로 되돌리는 함수. 알림 띠의 '되돌리기'에 쓴다 (디자인 리뷰 11/18 #2)
  VoidCallback ptUndo(PtBooking b) {
    final status = b.status;
    final waived = b.waived;
    final settled = b.settled;
    final reason = b.cancelReason;
    final left = ptLeft[b.member];
    // 시간 바꾸기 승인을 되돌리면 자동으로 취소됐던 원래 예약도 돌아온다 (결정 d1122-2)
    final original = b.replaces;
    final originalStatus = original?.status;
    return () => update(() {
          b.status = status;
          b.waived = waived;
          b.settled = settled;
          b.cancelReason = reason;
          if (original != null) original.status = originalStatus!;
          if (left != null) ptLeft[b.member] = left;
        });
  }

  /// PT 중: 선생님과 연결돼 있고 남은 PT가 1회 이상 (추천 기준, 사용자 요청 2026-11-19)
  bool get ptActive => role == 'member' && !ptEnded && (ptLeft[memberName] ?? 0) > 0;

  /// PT가 끝난(남은 횟수 0 또는 연결 끊김) 때. 그 뒤 [AppConfig.ptGraceDays]일 동안은 무료
  DateTime? ptFinishedAt;

  /// PT 회원 무료로 쓰는 중인지 (PT 중이거나 끝난 뒤 유예 기간). 월 무료 횟수를 세지 않는다
  bool get ptFree => ptActive || (ptFreeUntil?.isAfter(DateTime.now()) ?? false);

  /// 유예 기간이 끝나는 때. PT 중이면 null
  DateTime? get ptFreeUntil => ptActive ? null : ptFinishedAt?.add(const Duration(days: AppConfig.ptGraceDays));

  /// 지금 보여 줄 PT 끝 알림. 무료 기간이 끝나면 더 보이지 않는다 (결정 d1121-1)
  PtNotice? get ptEndNoticeNow {
    final from = ptFinishedAt;
    final until = ptFreeUntil;
    if (from == null || until == null) return null;
    final now = DateTime.now();
    if (!now.isBefore(until)) return null;
    // 닫지 않고 무료 기간 내내 보여 준다 (디자인 결정 d1123-1 '지금 그대로')
    return ptEndNotices(from).lastWhere((n) => !now.isBefore(n.at), orElse: () => ptEndNotices(from).first);
  }

  /// 수업 영상이 지워지기까지 남은 날. PT 중이면 null(계속 보관), PT가 끝나면 끝난 날부터 30일 (사용자 결정 2026-11-19)
  int? get videoDaysLeft {
    if (ptActive) return null;
    final from = ptFinishedAt;
    if (from == null) return AppConfig.videoKeepDays;
    return AppConfig.videoKeepDays - DateTime.now().difference(from).inDays;
  }

  /// 오늘 올린 식단 사진(글) 수
  /// 답변을 못 받은(실패한) 글은 빼고 센다. 받는 중인 글은 센다 (리뷰 11/21 #6)
  int get photosToday => mealPosts.where((p) => p.isToday && (p.replied || replyPending.contains(p))).length;

  /// 무료 PT 회원이 오늘 올릴 수 있는 사진을 다 올렸는지
  bool get photoLimitReached => ptFree && photosToday >= AppConfig.ptDailyPhotoLimit;

  /// 내 정보·식단 올리기 등에서 쓰는 사용량 한 줄
  String get aiUsageText =>
      ptFree ? 'PT 회원은 무료예요' : '이번 달 AI $aiUsedShown / ${AppConfig.freeMonthlyAiLimit}회 사용';

  void resetPt() {
    _ptBookings = null;
    _ptOpenSlots = null;
    ptFinishedAt = null;
    ptLeft
      ..clear()
      ..addAll({'김지아': 6, '이도현': 10, '박서연': 3});
  }
  final List<InviteCode> inviteCodes = [];
  final Set<String> savedVideos = {};

  /// 선생님이 저장한 일지 (목업, 회원별). 저장 결과가 화면에 바로 보이게 한다 (리뷰 11/04 #1)
  final Map<String, List<WorkoutLog>> sentLogs = {};

  /// 회원이 아직 열어 보지 않은 일지 (목업: 가장 최근 일지 하나로 시작)
  final Set<WorkoutLog> unseenLogs = {workoutLogs.first};

  /// 그 회원의 일지 목록 (최신이 위). 목업 일지(workoutLogs)는 처음 회원의 것으로 둔다
  List<WorkoutLog> logsOf(String member) => [
        ...?sentLogs[member],
        if (member == members.first) ...workoutLogs,
      ]..sort((a, b) => logDateOf(b.date).compareTo(logDateOf(a.date)));

  /// 회원별 개인운동 루틴 (그 주 월요일 → 루틴). 짜 둔 것과 회원에게 보낸 것을 나눠, 고치는 중인 내용이 회원에게 보이지 않게 한다
  final Map<String, Map<DateTime, PtRoutine>> routineDrafts = {};
  final Map<String, Map<DateTime, PtRoutine>> sentRoutines = {};
  final Map<String, RoutinePrefs> _routinePrefs = {};
  String routineNotice = '';

  /// 공지를 적은 주(월요일). 다른 주 루틴을 짤 때 지난 공지가 말없이 붙지 않게 알린다 (리뷰 12/31 #4)
  DateTime? routineNoticeWeek;
  RoutinePrefs routinePrefsOf(String member) => _routinePrefs[member] ??= RoutinePrefs();

  /// 선생님만 보는 수업루틴. 회원마다 마지막에 짠 것 하나
  final Map<String, ClassRoutine> classRoutines = {};
  final Map<String, ClassPrefs> _classPrefs = {};
  ClassPrefs classPrefsOf(String member) => _classPrefs[member] ??= ClassPrefs();

  /// 그 주의 개인운동 루틴. 고치는 중인 것이 있으면 그것
  PtRoutine? routineOfWeek(String member, DateTime monday) => routineDrafts[member]?[monday] ?? sentRoutines[member]?[monday];

  /// 오늘부터 가장 가까운 확정된 수업 날. 없으면 null
  DateTime? nextClassOf(String member) {
    final days = [
      for (final b in ptBookings)
        if (b.member == member && b.status == PtStatus.approved && !b.start.isBefore(todayDate)) DateTime(b.start.year, b.start.month, b.start.day),
    ]..sort();
    return days.firstOrNull;
  }

  /// 연결을 끊은 회원의 것을 지운다. 보낸 루틴은 회원의 것이라 남긴다
  void clearRoutines(String member) {
    routineDrafts.remove(member);
    _routinePrefs.remove(member);
    classRoutines.remove(member);
    _classPrefs.remove(member);
  }

  void resetRoutines() {
    routineDrafts.clear();
    sentRoutines.clear();
    _routinePrefs.clear();
    classRoutines.clear();
    _classPrefs.clear();
    routineNotice = '';
    routineNoticeWeek = null;
  }

  /// 지난번에 짠 루틴. 비슷하게 짜지 않으려고 본다
  PtRoutine? lastRoutineBefore(String member, DateTime week) => ([
        for (final r in {...?sentRoutines[member], ...?routineDrafts[member]}.values)
          if (r.week.isBefore(week)) r,
      ]..sort((a, b) => b.week.compareTo(a.week)))
          .firstOrNull;

  /// 그 주에 확정된 수업 요일 (1=월)
  Set<int> bookedWeekdays(String member, DateTime monday) {
    final end = DateTime(monday.year, monday.month, monday.day + 6);
    return {
      for (final b in ptBookings)
        if (b.member == member && (b.status == PtStatus.approved || b.status == PtStatus.done) && !b.start.isBefore(monday) && b.start.isBefore(end)) b.start.weekday,
    };
  }

  /// 그 회원의 마지막 일지 날짜. 일지가 없으면 null
  String? lastLogOf(String member) {
    final dates = [?lastLogDates[member], for (final log in logsOf(member)) log.date]
      ..sort((a, b) => logDateOf(b).compareTo(logDateOf(a)));
    return dates.isEmpty ? null : dates.first;
  }

  // 내 정보
  static const defaultPushTime = TimeOfDay(hour: 7, minute: 30);
  bool pushOn = true;
  TimeOfDay pushTime = defaultPushTime;

  /// 목업 전용: 실패 상황 미리 보기 (목록은 demo_bar.dart의 failModes)
  String failMode = '정상';

  void update(VoidCallback change) {
    _clearIfNewDay(); // 켜 둔 채 자정을 넘겼으면 어제 값에 이어 쓰지 않게 (리뷰 12/19 #2)
    final wasActive = ptActive;
    change();
    // PT가 끝난 날을 기억해 유예 기간을 센다. 다시 등록하면 지운다
    if (wasActive && !ptActive) ptFinishedAt = DateTime.now();
    if (ptActive) ptFinishedAt = null;
    notifyListeners();
    save();
  }

  bool get loggedIn => role != 'guest';
  bool get isGuest => role == 'guest';

  /// 식단·루틴을 만든 적이 없어 예시를 보고 있는 회원인지 (디자인 리뷰 12/21 #4)
  bool get showsExamplePlan => !planMade && !isGuest && role != 'trainer';

  /// 홈 첫 줄 인사. 로그인 안 했으면 낯선 '게스트님' 없이 (리뷰 11/04 #7)
  String get greeting => switch (role) {
        'trainer' => '안녕하세요, 선생님',
        'guest' => '안녕하세요',
        // 실제 로그인이면 내 닉네임으로, 없으면 이름 없이 (리뷰 11/05 #3).
        // 데모 바로 본 목업 계정은 누군가의 계정으로 오해하지 않게 '예시 회원' (사용자 요청 2026-12-10)
        _ when AuthService.signedIn => AuthService.nickname == null ? '안녕하세요' : '안녕하세요, ${AuthService.nickname}님',
        _ => '안녕하세요, 예시 회원님',
      };

  /// 몸 정보에서 고쳐야 할 칸과 안내 문구. 몸 정보 화면과 '루틴 만들기'가 같이 쓴다 (리뷰 12/27 #1)
  Map<String, String> get bodyErrors => {
        if (sex.isEmpty) 'sex': '성별을 골라 주세요',
        ...validateBody(
            height: height,
            age: age,
            weight: weight,
            muscle: muscleUnknown ? '' : muscle,
            bodyFat: bodyFatUnknown ? '' : bodyFat,
            bodyFatPercent: bodyFatUnit == '%'),
      };

  TdeeResult get tdee => calcTdee(
        sex: sex.isEmpty ? exampleBody.sex : sex,
        heightCm: double.tryParse(height) ?? 175,
        age: int.tryParse(age) ?? 30,
        weightKg: double.tryParse(weight) ?? 72,
        bodyFatKg: bodyFatKg,
        currentIntensity: currentIntensity,
        goal: goal,
      );

  /// 지금 적용되는 강도 규칙 (처음 몇 주는 낮춰서 시작할 수 있다). 여러 화면이 같이 쓴다 (디자인 리뷰 10/31 #7)
  IntensityRule get intensityRule => intensityRules[effectiveIntensity(desired: desiredIntensity, current: currentIntensity)]!;

  /// 조건(장소·장비·소음·시간·통증)을 반영한 이번 주 루틴
  List<WorkoutDay> get week => demoWeek(
      place: place, homeGear: homeGear, noise: noise, minutes: minutes, painAreas: painAreas, daysPerWeek: daysPerWeek,
      desiredIntensity: desiredIntensity, currentIntensity: currentIntensity,
      startDay: inFirstWeek ? planStartedOn!.weekday - 1 : null);

  /// 처음 루틴을 만든 날. 그 주에는 이날부터 남은 날에 운동일을 넣는다 (결정 d1205-1)
  DateTime? planStartedOn;

  /// 지금 식단·루틴 기간이 시작한 날과 만들 때 고른 기간 (결정 d1226-1)
  DateTime? planPeriodFrom;
  String planPeriod = '일주일';

  /// 고른 기간이 다 지났는지. 지나도 식단·루틴은 그대로 보여 주고 띠로 알리기만 한다 (결정 d1226-1)
  bool get planPeriodEnded {
    final from = planPeriodFrom;
    // 쉬는 중에는 재촉하지 않는다. 쉰 날은 쉬기를 끝낼 때 기간에서 뺀다 (결정 d1227-2)
    if (from == null || restMode || !planMade || isGuest || role == 'trainer') return false;
    return _daysBetween(from, today) >= (planPeriod == '한 달' ? 30 : 7);
  }

  /// 첫 주에서 시작하기 전 요일인지. 쉰 날이 아니라 앱을 쓰기 전이다 (리뷰 12/20 #5)
  bool beforeStart(int weekday) => inFirstWeek && weekday < planStartedOn!.weekday - 1;

  /// 주 중간에 처음 시작한 그 주인지. 월요일에 시작했으면 보통 주와 같다
  bool get inFirstWeek {
    final s = planStartedOn;
    if (s == null || s.weekday == DateTime.monday) return false;
    final monday = DateTime(s.year, s.month, s.day - (s.weekday - 1));
    return !today.isBefore(DateTime(s.year, s.month, s.day)) && today.isBefore(DateTime(monday.year, monday.month, monday.day + 7));
  }

  String get conditionText {
    final where = switch (place) {
      '헬스장' => '헬스장',
      '둘 다' => '헬스장+집 $homeGearText${noise == '예' ? ' · 조용히' : ''}',
      _ => '집 $homeGearText${noise == '예' ? ' · 조용히' : ''}',
    };
    return '$where · $minutes · 주 $daysPerWeek';
  }

  /// 오늘이 월(0)~일(6) 중 어느 칸인지. 식단·운동 탭의 '오늘' 칸과 홈 오늘 루틴·식단이 같이 쓴다 (리뷰 12/05 #2)
  /// 시험에서는 todayOverride로 요일을 고정한다
  int? todayOverride;
  int get todayIndex => todayOverride ?? DateTime.now().weekday - 1;

  /// 오늘 날짜(시각 없이). 홈 최근 7일과 내 기록 요일·달력이 같이 쓴다 (리뷰 12/10 #1). 시험에서는 dateOverride로 고정
  DateTime? get dateOverride => mock.dateOverride;
  set dateOverride(DateTime? d) => mock.dateOverride = d;
  DateTime get today => todayDate;

  /// 오늘 루틴
  WorkoutDay get todayWorkout => week[todayIndex];

  /// 요일별 식단. 목업 식단 2개를 요일로 돌려 쓴다
  /// 식비 예산을 정했으면 그 안에 들게 더 싼 음식으로 바꾼 식단 (docs/식비_예산_설계.md)
  List<Meal> mealsOn(int day) => _weekMeals[day];
  List<List<Meal>> get _baseWeek => [for (var i = 0; i < 7; i++) mealDays[i % 2]];
  List<List<Meal>> get _weekMeals {
    final week = _baseWeek;
    final budget = weeklyBudget;
    if (budget == null || !usesBudget) return week;
    return fitToBudget(week, budget, snack: budgetSnack, allergies: allergies, allergyNote: allergyNote);
  }

  /// 식비 예산을 쓰는지. 예산을 정했고, 비회원도 아직 예시 식단도 아닐 때 (디자인 리뷰 12/22 #6)
  bool get usesBudget => weeklyBudget != null && !isGuest && !showsExamplePlan;

  /// 바꿀 수 있는 음식을 모두 싼 것으로 바꿨을 때의 일주일 재료값. 고르기 전에 알려 준다 (디자인 리뷰 12/22 #2)
  double minWeekCost({required bool snack}) => costOf(
          fitToBudget(_baseWeek, 0, snack: snack, allergies: allergies, allergyNote: allergyNote).expand((d) => budgetMeals(d, snack: snack)))
      .won;

  /// 예산 창의 금액 버튼. 이미 예산에 맞춰 바꾼 뒤에도 처음 식단 값으로 정해 버튼이 흔들리지 않게 한다 (결정 d1223-1)
  List<int> budgetChoicesFor({required bool snack}) =>
      budgetChoices(minWeekCost(snack: snack), costOf(_baseWeek.expand((d) => budgetMeals(d, snack: snack))).won);

  /// 이번 주 재료값. 간식을 빼기로 했으면 간식은 세지 않는다
  MealCost get weekCost => weekCostWith(snack: budgetSnack);

  /// 지금 식단의 일주일 재료값. 예산 창에서 간식을 넣을지 고르는 동안에도 쓴다 (리뷰 12/23 #2)
  MealCost weekCostWith({required bool snack}) => costOf(_weekMeals.expand((d) => budgetMeals(d, snack: snack)));
  List<Meal> get todayMeals => mealsOn(todayIndex);

  /// 이번 주 운동하는 날 수 (쉬는 날 제외)
  int get workoutDaysThisWeek => week.where((d) => !d.isRest).length;

  /// 이번 주(월요일부터)에 적었는지. 지난주 기록이면 새로 적는다. 전에는 늘 앞 기록을 덮어써서 쌓이지 않았다
  bool get weightLoggedThisWeek =>
      weightLogs.isNotEmpty && !weightLogs.last.day.isBefore(DateTime(today.year, today.month, today.day - (today.weekday - 1)));

  /// 몸 정보에서 몸무게를 바꿔 저장하면 이번 주 기록도 같이 고친다. 없으면 새로 넣는다 (리뷰 12/26 #2)
  /// [opened]는 화면을 열 때의 몸무게. 기록이 하나도 없고 바꾸지도 않았으면 넣지 않는다
  void syncWeightLog(String opened) {
    final kg = double.tryParse(weight);
    if (kg == null) return;
    final last = weightLogs.lastOrNull;
    if (last == null ? weight == opened : last.kg == kg) return;
    if (weightLoggedThisWeek) weightLogs.removeLast();
    weightLogs.add(WeightLog(today, kg));
  }

  /// 오늘 식단표에서 '먹었어요'를 누른 끼니 (결정 d1101-3)
  final Set<String> eatenMeals = {};

  /// AI 답변을 받는 중인 식단 글. 화면을 나가도 뒤에서 계속 받는다 (결정 d1116-1)
  final Set<MealPost> replyPending = Set.identity();

  /// '먹었어요'를 누른 끼니에서 고른 양: '조금' · '다 먹음' · '더 먹음'. 없으면 '다 먹음' (결정 d1112-2)
  final Map<String, String> eatenAmounts = {};
  String eatenAmount(String slot) => eatenAmounts[slot] ?? '다 먹음';

  /// '직접 입력'으로 적은 끼니별 음식 (사용자 요청 2026-12-28)
  final Map<String, List<EatenFood>> eatenFoods = {};

  /// '먹었어요'를 누른 끼니의 칼로리. 직접 넣었으면 그 음식의 합, 아니면 식단표 칼로리에 양을 곱한 값
  int eatenKcal(String slot, int planKcal) {
    final foods = eatenAmount(slot) == customAmount ? eatenFoods[slot] : null;
    return foods == null || foods.isEmpty ? amountKcal(planKcal, eatenAmount(slot)) : eatenFoodsKcal(foods);
  }

  void setEaten(String slot, String amount, {List<EatenFood>? foods}) => update(() {
        eatenMeals.add(slot);
        eatenAmounts[slot] = amount;
        foods == null ? eatenFoods.remove(slot) : eatenFoods[slot] = [...foods];
      });

  void clearEaten(String slot) => update(() {
        eatenMeals.remove(slot);
        eatenAmounts.remove(slot);
        eatenFoods.remove(slot);
      });

  /// 올렸거나 '먹었어요'를 눌렀으면 오늘 식단을 기록한 것으로 본다
  bool get mealPostedToday => mealPosts.any((p) => p.isToday) || eatenMeals.isNotEmpty;
  /// 오늘 먹은 칼로리: '먹었어요'를 누른 끼니는 식단표 칼로리, 같은 끼니에 올린 식단이 있으면 AI 추정값.
  /// 올린 끼니는 먹은 것으로 보고 두 번 세지 않는다 (결정 d1107-2)
  int get todayEatenKcal {
    var sum = 0;
    for (final m in todayMeals) {
      final posted = postedKcal(m.title);
      if (posted != null) {
        sum += posted;
      } else if (eatenMeals.contains(m.title)) {
        sum += eatenKcal(m.title, m.kcal);
      }
    }
    return sum;
  }

  /// 오늘 그 끼니에 올린 식단 중 회원이 칼로리를 고친 것이 있는지 (리뷰 11/12 #1)
  /// 모두 고친 값일 때만 true. 하나라도 AI 값이면 '약'으로 보인다 (리뷰 11/13 #5)
  bool postedKcalEdited(String slot) {
    final posts = mealPosts.where((p) => p.isToday && p.date == '오늘 $slot' && p.kcal != null);
    return posts.isNotEmpty && posts.every((p) => p.kcalEdited);
  }

  /// 오늘 그 끼니에 올린 식단의 AI 추정 칼로리 합. 같은 끼니를 두 번 올리면 더한다. 안 올렸으면 null (리뷰 11/11 #4)
  int? postedKcal(String slot) {
    final posts = mealPosts.where((p) => p.isToday && p.date == '오늘 $slot' && p.kcal != null);
    return posts.isEmpty ? null : posts.fold<int>(0, (s, p) => s + p.kcal!);
  }

  /// 오늘 그 끼니에 식단을 올렸는지. 받는 중·받음·못 받음 모두 포함 (디자인 리뷰 11/17 #4)
  bool postedToday(String slot) => mealPosts.any((p) => p.isToday && p.date == '오늘 $slot');

  /// 오늘 그 끼니에 올렸지만 AI 답변을 하나도 못 받았는지. 먹은 것으로 체크는 하고 칼로리는 안 더한다 (결정 d1113-2)
  /// 답변을 받는 중인 글은 실패로 보이지 않게 뺀다 (리뷰 11/17 #1)
  bool postedUnreplied(String slot) =>
      postedKcal(slot) == null &&
      !postedReplying(slot) &&
      mealPosts.any((p) => p.isToday && p.date == '오늘 $slot' && !p.recordOnly);

  /// 오늘 그 끼니를 AI 답변 없이 기록만 했는지 (결정 d1201-1). 먹은 것으로 체크하고, 먹은 양을 고르면 식단표 칼로리로 센다 (결정 d1212-1)
  bool postedRecordOnly(String slot) =>
      postedKcal(slot) == null && mealPosts.any((p) => p.isToday && p.date == '오늘 $slot' && p.recordOnly);

  /// 오늘 그 끼니에 올린 글의 AI 답변을 아직 받는 중인지 (리뷰 11/17 #1)
  bool postedReplying(String slot) =>
      postedKcal(slot) == null && mealPosts.any((p) => p.isToday && p.date == '오늘 $slot' && replyPending.contains(p));

  bool get recordedToday => mealPostedToday || workoutDone;

  /// 실제로 로그인한 회원이 자기 기록을 보는 중인지. 둘러보기·데모·선생님의 '화면 바꿔 보기'는 예시 기록을 본다.
  /// 실제 회원에게 예시(연속 6일, 어제 점심 글 등)가 내 기록처럼 보이지 않게 여기서 가른다
  bool get usesRealRecords => AuthService.signedIn && !isGuest && !trainerSeesMember;

  /// 식단만 기록한 날도 연속 기록이 끊기지 않게 남긴 날짜('2026-12-14')
  final Set<String> mealRecordDays = {};

  /// 쉬기 모드로 쉰 날짜. 연속 기록이 유지된다
  final Set<String> restModeDays = {};

  /// [ago]일 전에 식단을 기록했는지
  bool recordedMealAgo(int ago) => mealRecordDays.contains(_day(DateTime(today.year, today.month, today.day - ago)));

  bool _recordedOn(DateTime d) => didWorkoutOn(d) || mealRecordDays.contains(_day(d));

  /// 루틴의 쉬는 날이거나 쉬기 모드였는지. 지난주까지도 지금 루틴의 요일로 본다
  bool _restedOn(DateTime d, List<WorkoutDay> plan) {
    if (restModeDays.contains(_day(d))) return true;
    final paused = restModeFrom;
    if (restMode && paused != null && !d.isBefore(paused) && !d.isAfter(today)) return true;
    final start = planStartedOn;
    if (!planMade || (start != null && d.isBefore(DateTime(start.year, start.month, start.day)))) return false;
    return plan[d.weekday - 1].isRest;
  }

  /// 실제 회원의 그날이 쉬는 날인지 (최근 7일 동그라미·달력)
  bool isRealRestDay(DateTime d) => _restedOn(d, week);

  /// 연속 기록. 오늘 아직 기록하지 않았으면 어제까지 센다. 쉬는 날은 기록한 날 사이나 뒤에 있을 때만 이어 센다
  int get streak {
    if (!usesRealRecords) return 6 + (recordedToday ? 1 : 0);
    final plan = week;
    var count = recordedToday ? 1 : 0, rests = 0;
    for (var ago = 1;; ago++) {
      final d = DateTime(today.year, today.month, today.day - ago);
      if (_recordedOn(d)) {
        count += rests + 1;
        rests = 0;
      } else if (_restedOn(d, plan) && ago < 3660) {
        rests++;
      } else {
        return count;
      }
    }
  }

  /// 가장 길었던 연속 기록
  int get longestStreak {
    if (!usesRealRecords) return math.max(pastLongestStreak, streak);
    return math.max(_longestBeforeToday, streak);
  }

  int get _longestBeforeToday {
    final days = extraWorkoutDays.union(mealRecordDays).map(_parseDay).toList()..sort();
    if (days.isEmpty) return 0;
    final plan = week;
    var best = 0, run = 0, rests = 0;
    for (var d = days.first; d.isBefore(today); d = DateTime(d.year, d.month, d.day + 1)) {
      if (_recordedOn(d)) {
        run += rests + 1;
        rests = 0;
        best = math.max(best, run);
      } else if (run > 0 && _restedOn(d, plan)) {
        rests++;
      } else {
        run = rests = 0;
      }
    }
    return best;
  }

  /// 한 번 받은 배지. 달이 바뀌거나 루틴의 쉬는 날이 바뀌어도 사라지지 않게 폰에 남긴다 (리뷰 01/02 #2)
  final Set<String> earnedBadges = {};

  /// 오늘 것은 완료를 취소할 수 있으니 지난 날의 기록으로 정해진 것만 남긴다
  void _keepBadges() {
    if (!usesRealRecords) return;
    earnedBadges.addAll([
      if (mealRecordDays.isNotEmpty) firstMealBadge,
      if (_longestBeforeToday >= 7) weekStreakBadge,
      if (firstLogSeen) firstLogBadge,
      if (_bestMonthBeforeToday >= 20) monthBadge,
    ]);
  }

  /// 운동을 가장 많이 한 달의 횟수
  int get _bestMonthBeforeToday {
    final months = <String, int>{};
    for (final d in extraWorkoutDays) {
      months.update(_month(_parseDay(d)), (n) => n + 1, ifAbsent: () => 1);
    }
    return months.values.fold(0, math.max);
  }

  /// 전에 받은 배지인지. 오늘 막 채운 것은 화면에서 지금 숫자로 본다
  bool hasBadge(String name) =>
      earnedBadges.contains(name) || (name == weekStreakBadge && longestStreak >= 7) || (name == monthBadge && _bestMonthBeforeToday >= 20);

  static const firstMealBadge = '첫 식단', weekStreakBadge = '7일 연속', firstLogBadge = '첫 PT 일지 확인', monthBadge = '한 달 운동 20회';

  static DateTime _parseDay(String s) {
    final [y, m, d] = s.split('-');
    return DateTime(int.parse(y), int.parse(m), int.parse(d));
  }

  /// 이 폰의 기록이 어느 계정 것인지. 로그인이 저절로 끊긴 뒤 다른 사람이 로그인하면 앞사람 기록을 지운다
  String? dataOwner;

  /// 실제 계정이 로그인했을 때 폰에 남은 기록의 주인을 맞춘다.
  /// 같은 계정이면 그대로 이어 쓰고, 둘러보며 적은 몸 정보(주인 없음)는 그 계정이 이어받는다
  void adoptAccount(String id) => update(() {
        if (dataOwner == id) return;
        if (dataOwner != null) {
          clearLogDrafts();
          clearAccountData();
          // 앞사람이 하던 루틴 만들기로 이어지지 않게
          continueToGenerate = false;
          // 처음 들어온 것처럼 동의 확인부터 거치게
          role = 'guest';
        }
        dataOwner = id;
        aiUsed = 0;
      });

  /// 실제 회원에게는 예시 식단 글을 보이지 않는다
  void dropExamplePosts() => mealPosts.removeWhere(initialMealPosts.contains);

  /// 이번 달 무료 횟수를 다 썼는지 (실제로 다 쓴 경우와 목업의 '횟수 소진' 미리 보기)
  /// 답변을 받는 중인 글도 곧 1회가 되니 같이 센다. 연달아 올려 한도를 넘지 않게 (리뷰 11/17 #4)
  /// PT 회원 무료 이용 중에는 월 횟수를 세지 않는다 (사용자 결정 2026-11-19)
  bool get quotaExhausted =>
      failMode == '횟수 소진' || (!ptFree && aiUsed + replyPending.length >= AppConfig.freeMonthlyAiLimit);

  /// 화면에 보여 줄 이번 달 사용 횟수 (식단 올리기·내 정보가 같은 숫자를 쓴다, 리뷰 11/01 #1)
  int get aiUsedShown => quotaExhausted ? AppConfig.freeMonthlyAiLimit : aiUsed;

  /// 내 정보에서 고치다가 저장하지 않고 나가면 되돌리기 위한 값 (결정 dd1105-edit)
  Map<String, Object> bodySnapshot() => {
        'text': [sex, height, age, weight, muscle, bodyFat, bodyFatUnit, goal, currentIntensity, desiredIntensity, place, noise, minutes, daysPerWeek, allergyNote],
        'flags': [muscleUnknown, bodyFatUnknown],
        'homeGear': [...homeGear],
        'allergies': [...allergies],
        'painAreas': [...painAreas],
      };

  /// [before](bodySnapshot) 뒤로 몸무게만 바뀌었는지 (리뷰 12/27 #3)
  bool onlyWeightChanged(Map<String, Object> before) {
    final now = bodySnapshot();
    final old = [...before['text']! as List<String>];
    if (old[3] == weight) return false;
    old[3] = weight;
    return '${{...before, 'text': old}}' == '$now';
  }

  /// [bodyOnly]면 몸 정보 화면의 칸만 되돌리고, 운동 조건·못 먹는 음식은 그대로 둔다 (리뷰 12/27 #1)
  void restoreBody(Map<String, Object> s, {bool bodyOnly = false}) => update(() {
        final t = s['text']! as List<String>;
        sex = t[0];
        height = t[1];
        age = t[2];
        weight = t[3];
        muscle = t[4];
        bodyFat = t[5];
        bodyFatUnit = t[6];
        goal = t[7];
        final f = s['flags']! as List<bool>;
        muscleUnknown = f[0];
        bodyFatUnknown = f[1];
        if (bodyOnly) return;
        currentIntensity = t[8];
        desiredIntensity = t[9];
        place = t[10];
        noise = t[11];
        minutes = t[12];
        daysPerWeek = t[13];
        allergyNote = t[14];
        homeGear = [...s['homeGear']! as List<String>];
        allergies = [...s['allergies']! as List<String>];
        painAreas = [...s['painAreas']! as List<String>];
      });

  /// 내 정보의 로그아웃. 같은 폰에서 다른 사람이 로그인할 수 있으니, 동의 기록을 서버에 두기 전까지는
  /// 동의도 처음으로 돌린다 (리뷰 11/05 #4). 데모 바로 역할을 바꾸는 건 switchRole
  void logout() {
    clearAccountData();
    switchRole('guest');
  }

  /// 폰에 남은 한 사람의 기록과 정보를 모두 지운다. 로그아웃할 때와 다른 계정이 로그인했을 때 쓴다
  void clearAccountData() {
    dataOwner = null;
    mealRecordDays.clear();
    restModeDays.clear();
    earnedBadges.clear();
    consented = false;
    trainerSeesMember = false;
    consentedAt = null;
    ptEnded = false; // 다음 사람에게 앞사람 일지가 보이지 않게 (리뷰 11/07 #1)
    resetPt();
    // 폰에 남은 몸 정보를 지운다 (결정 d1104-4). 계정에서 다시 불러오는 건 회원 정보 표를 만들 때
    sex = height = age = weight = '';
    muscle = '';
    muscleUnknown = false;
    bodyFat = '';
    bodyFatUnknown = false;
    bodyFatUnit = 'kg';
    goal = '감량';
    calorieCalculated = false;
    allergies = [];
    allergyNote = '';
    painAreas = [];
    weightLogs = [];
    hideWeightChart = false;
    workoutHistory.clear();
    // 다음 사람에게 앞사람 기록이 보이지 않게 계정에 속한 값을 모두 지운다 (리뷰 11/07 #3). 로그인 방법 안내는 남긴다
    currentIntensity = '중';
    desiredIntensity = '중';
    place = '헬스장';
    homeGear = [];
    noise = '예';
    minutes = '30분';
    period = '일주일';
    daysPerWeek = '3일';
    weeklyBudget = null;
    budgetSnack = true;
    lastWeights.clear();
    favorites.clear();
    extraWorkoutDays.clear();
    mealPosts
      ..clear()
      ..addAll(initialMealPosts);
    eatenMeals.clear();
    eatenAmounts.clear();
    eatenFoods.clear();
    replyPending.clear();
    planOutdated = false;
    planMade = false;
    planStartedOn = null;
    planPeriodFrom = null;
    planPeriod = '일주일';
    marketingOptIn = false;
    checked.clear();
    checkedAdded.clear();
    addedExercises.clear();
    session = null;
    finishedSession = null;
    workoutDone = false;
    restMode = false;
    restModeFrom = null;
    restModeExpired = false;
    pushOn = true;
    pushTime = defaultPushTime;
    firstLogSeen = false;
    freezesLeft = 1;
    aiUsed = 2;
    missions.clear();
    missionSentAt.clear();
    missionDrafts.clear();
    inviteDraft = '';
    sentLogs.clear();
    resetRoutines();
    inviteCodes.clear();
    removedMembers.clear();
  }

  /// 선생님 계정이 '화면 바꿔 보기'에서 고른다. 회원 화면은 예시 식단·루틴으로 채워진다
  void viewAs(String newRole) {
    trainerSeesMember = newRole != 'trainer';
    switchRole(newRole);
  }

  void switchRole(String newRole) {
    role = newRole;
    // 로그아웃하면 실제 로그인도 끊는다
    if (newRole == 'guest') AuthService.signOut();
    entered = newRole != 'guest';
    // 데모 바로 바꾼 역할은 이미 가입·동의를 마친 계정으로 본다
    if (newRole != 'guest') consented = true;
    // 데모 계정은 예시 식단·루틴을 이미 만든 것으로 본다
    planMade = newRole != 'guest';
    // 예시 식단에 맞는 예시 몸 정보도 채운다. 이미 적은 값은 그대로 둔다
    if (newRole != 'guest') {
      if (sex.isEmpty) sex = exampleBody.sex;
      if (height.isEmpty) height = exampleBody.height;
      if (age.isEmpty) age = exampleBody.age;
      if (weight.isEmpty) weight = exampleBody.weight;
    }
    tab = 0;
    continueToGenerate = false;
    continueToPtCode = false;
    notifyListeners();
    save();
    demoNavigatorKey.currentState?.pushNamedAndRemoveUntil(
        newRole == 'guest' ? Routes.start : Routes.main, (_) => false);
  }

  // ── 기기 저장 ─────────────────────────────────────────

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('role', role);
    await p.setBool('entered', entered);
    await p.setBool('trainerSeesMember', trainerSeesMember);
    await p.setBool('consented', consented);
    if (consentedAt == null) {
      await p.remove('consentedAt');
    } else {
      await p.setString('consentedAt', consentedAt!.toIso8601String());
    }
    await p.setBool('planOutdated', planOutdated);
    await p.setBool('planMade', planMade);
    await p.setString('planPeriod', planPeriod);
    if (planPeriodFrom == null) {
      await p.remove('planPeriodFrom');
    } else {
      await p.setString('planPeriodFrom', planPeriodFrom!.toIso8601String());
    }
    if (planStartedOn == null) {
      await p.remove('planStartedOn');
    } else {
      await p.setString('planStartedOn', planStartedOn!.toIso8601String());
    }
    await p.setStringList('consentedAccounts', consentedAccounts.toList());
    await p.setBool('marketingOptIn', marketingOptIn);
    await p.setStringList('marketingAccounts', marketingAccounts.toList());
    await p.setBool('continueToGenerate', continueToGenerate);
    await p.setBool('continueToPtCode', continueToPtCode);
    await p.setStringList('profile', [
      sex, height, age, weight, muscle, '$muscleUnknown', bodyFat, '$bodyFatUnknown', goal,
      '$calorieCalculated', currentIntensity, desiredIntensity, place, '', noise, minutes,
      daysPerWeek, allergyNote,
    ]);
    await p.setStringList('homeGear', homeGear);
    await p.setString('bodyFatUnit', bodyFatUnit);
    if (weeklyBudget == null) {
      await p.remove('weeklyBudget');
    } else {
      await p.setInt('weeklyBudget', weeklyBudget!);
    }
    await p.remove('budgetEating'); // 이제 묻지 않는 값은 폰에도 남기지 않는다 (결정 d1223-2)
    await p.setBool('budgetSnack', budgetSnack);
    await p.setBool('restSound', restSound);
    await p.setBool('hideWeightChart', hideWeightChart);
    // 쉬기 모드와 매일 알림도 앱을 다시 열었을 때 그대로 (리뷰 12/27 #2)
    await p.setBool('restMode', restMode);
    await p.setBool('restModeExpired', restModeExpired);
    if (restModeFrom == null) {
      await p.remove('restModeFrom');
    } else {
      await p.setString('restModeFrom', restModeFrom!.toIso8601String());
    }
    await p.setBool('pushOn', pushOn);
    await p.setInt('pushMinutes', pushTime.hour * 60 + pushTime.minute);
    await p.setBool('ptEnded', ptEnded);
    // 선생님이 넣은 횟수가 앱을 다시 켜도 남게. PT 끝난 날과 함께 저장해야 화면이 어긋나지 않는다 (리뷰 11/22 #2)
    await p.setStringList('ptLeft', [for (final e in ptLeft.entries) '${e.key}|${e.value}']);
    // 앱을 다시 켜도 무료 유예와 영상 남은 날이 이어지게 (리뷰 11/21 #2)
    if (ptFinishedAt == null) {
      await p.remove('ptFinishedAt');
    } else {
      await p.setString('ptFinishedAt', ptFinishedAt!.toIso8601String());
    }
    if (lastLoginProvider != null) await p.setString('lastLoginProvider', lastLoginProvider!);
    await p.setStringList('favorites', favorites.toList());
    await p.setStringList('lastWeights', [for (final e in lastWeights.entries) '${e.key}|${e.value}']);
    await p.setStringList('allergies', allergies);
    await p.setStringList('painAreas', painAreas);
    await p.setStringList('weightLogs', [for (final w in weightLogs) '${w.day.toIso8601String()}|${w.kg}']);
    await p.setStringList('extraWorkoutDays', extraWorkoutDays.toList());
    await p.setStringList('mealRecordDays', mealRecordDays.toList());
    await p.setStringList('restModeDays', restModeDays.toList());
    _keepBadges();
    await p.setStringList('earnedBadges', earnedBadges.toList());
    await p.setBool('firstLogSeen', firstLogSeen);
    if (dataOwner == null) {
      await p.remove('dataOwner');
    } else {
      await p.setString('dataOwner', dataOwner!);
    }
    // 선생님이 쓰던 일지와 보낸 일지. 서버에 저장하기 전까지 새로고침해도 사라지지 않게
    await p.setString('logDrafts', jsonEncode({for (final e in logDrafts.entries) e.key: e.value.toJson()}));
    await p.setString('sentLogs', jsonEncode({for (final e in sentLogs.entries) e.key: [for (final l in e.value) l.toJson()]}));
    // 짠 루틴과 회원별 설정도 이 기기에만 (리뷰 12/30 #2)
    await p.setString('ptRoutines', jsonEncode(_routinesJson()));
    await p.setStringList('workoutHistory', [for (final r in workoutHistory.values) jsonEncode(r.toJson())]);
    // 이번 달 AI 사용 횟수는 달과 함께. 새로고침해도 이어지고, 달이 바뀌면 0부터 (리뷰 12/10 #4)
    await p.setString('aiUsedMonth', _month(DateTime.now()));
    await p.setInt('aiUsed', aiUsed);
    await saveWorkout();
  }

  /// '오늘' 값(운동 완료·체크·먹은 끼니)이 어느 날 것인지. 날짜가 바뀐 뒤 저장해도 새 날짜로 굳지 않게 따로 둔다 (리뷰 12/19 #1)
  DateTime stateDay = DateTime.now();

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';
  static String _month(DateTime d) => '${d.year}-${d.month}';

  /// 전날 시작해 끝내지 않은 운동. 앱을 열면 어제 기록으로 남길지 묻는다 (결정 d1206-1)
  bool get staleSession => session != null && _day(session!.startedAt) != _day(DateTime.now());

  /// 어제 하던 운동을 기록으로 남긴다: 체크한 세트의 무게를 다음 운동에 채우고, 진행 중인 운동은 닫는다.
  /// 오늘 체크·완료에는 넣지 않는다 (어제 한 운동이라서)
  /// 지난 운동 날짜('2026-12-14'). 완료한 날은 날짜가 바뀔 때 들어가고 (리뷰 12/19 #1), 어제 하던 운동은 '어제 기록으로 남기기'하면 들어간다.
  /// 내 기록 달력·최근 7일·연속 기록에 그날 운동한 것으로 센다 (결정 d1211-1)
  final Set<String> extraWorkoutDays = {};
  bool didWorkoutOn(DateTime d) => extraWorkoutDays.contains(_day(d));

  /// 앱을 켜 둔 채 날짜가 바뀌었으면 오늘 값만 비운다. 앱이 다시 앞으로 올 때 부른다 (리뷰 12/19 #2)
  void startNewDay() {
    if (_clearIfNewDay()) update(() {});
  }

  /// 완료한 운동은 그 날짜의 기록으로 남기고, 진행 중인 운동은 지우지 않는다(어제 운동을 묻는 창에서 정리).
  /// 올린 식단 글은 지우지 않고 그 날짜의 지난 글로 바꾼다
  bool _clearIfNewDay() {
    final now = DateTime.now();
    if (_day(stateDay) == _day(now)) return false;
    // 답변을 받는 중인 글이 있으면 1~2초 뒤 답변이 온 다음에 비운다. 글을 바꾸면 답변이 갈 곳을 잃는다
    if (replyPending.isNotEmpty) return false;
    if (mealPostedToday) mealRecordDays.add(_day(stateDay));
    if (workoutDone) {
      extraWorkoutDays.add(_day(stateDay));
      // 완료까지 한 운동은 이미 기록했으니 또 묻지 않는다 (리뷰 12/20 #1)
      if (session != null && _day(session!.startedAt) == _day(stateDay)) session = null;
    }
    _expireRestMode();
    finishedSession = null;
    workoutDone = false;
    checked.clear();
    checkedAdded.clear();
    addedExercises.clear();
    eatenMeals.clear();
    eatenAmounts.clear();
    eatenFoods.clear();
    for (var i = 0; i < mealPosts.length; i++) {
      if (mealPosts[i].isToday) mealPosts[i] = mealPosts[i].asPast('${stateDay.month}월 ${stateDay.day}일');
    }
    if (_month(stateDay) != _month(now)) aiUsed = 0;
    stateDay = now;
    return true;
  }

  void keepStaleSession() => update(() {
        if (session case final s?) {
          extraWorkoutDays.add(_day(s.startedAt));
          _keepHistory(s);
        }
        for (final x in session?.items ?? const <SessionExercise>[]) {
          final kg = x.sets.where((s) => s.done && s.kg.trim().isNotEmpty).lastOrNull?.kg.trim();
          if (kg != null) lastWeights[x.name] = kg;
        }
        session = null;
      });

  /// '어제 기록으로 남기기'를 되돌린다. 그날 이미 있던 기록([hadRecord])은 지우지 않는다 (리뷰 12/20 #3)
  void undoKeepSession(WorkoutSession s, {required bool hadRecord, required Map<String, String> weights}) => update(() {
        session = s;
        if (!hadRecord) extraWorkoutDays.remove(_day(s.startedAt));
        workoutHistory.remove(_day(s.startedAt));
        lastWeights
          ..clear()
          ..addAll(weights);
      });

  /// 화면의 체크가 어제 것인지. 자정이 지났는데 아직 오늘 값을 비우지 않은 상태 (리뷰 12/20 #3)
  bool get dayChanged => _day(stateDay) != _day(DateTime.now());

  /// 자정 전에 체크해 둔 운동을 자정이 지나 완료하면 그날 기록으로 넣고 오늘은 빈 채로 시작한다. 되돌릴 때 쓸 함수를 돌려준다 (리뷰 12/20 #3)
  VoidCallback finishPastDay() {
    final pastDay = stateDay, day = _day(stateDay);
    final hadRecord = extraWorkoutDays.contains(day);
    // 되돌리면 체크·추가한 운동과 먹은 끼니도 누르기 전 그대로 (리뷰 12/23 #4)
    final before = (
      checked: {...checked}, checkedAdded: {...checkedAdded}, added: [...addedExercises],
      meals: {...eatenMeals}, amounts: {...eatenAmounts}, foods: {...eatenFoods}, posts: [...mealPosts], aiUsed: aiUsed,
    );
    update(() => extraWorkoutDays.add(day));
    final usedAfter = aiUsed;
    return () {
      if (!hadRecord) extraWorkoutDays.remove(day);
      // 그사이 오늘 것을 새로 적었으면 어제 체크를 되살리지 않는다. 오늘 기록과 섞이거나 지워지지 않게
      final todayEmpty = !workoutDone && checked.isEmpty && checkedAdded.isEmpty && addedExercises.isEmpty &&
          eatenMeals.isEmpty && aiUsed == usedAfter && !mealPosts.any((m) => m.isToday);
      if (day != _day(stateDay) && todayEmpty) {
        // 어제 상태로 되돌린다. update()는 날이 바뀐 값을 비우므로 부르지 않는다
        stateDay = pastDay;
        checked.addAll(before.checked);
        checkedAdded.addAll(before.checkedAdded);
        addedExercises.addAll(before.added);
        eatenMeals.addAll(before.meals);
        eatenAmounts.addAll(before.amounts);
        eatenFoods.addAll(before.foods);
        mealPosts..clear()..addAll(before.posts);
        aiUsed = before.aiUsed;
      }
      notifyListeners();
      save();
    };
  }

  /// 깜빡한 운동은 어제 것까지만 나중에 완료로 표시한다 (결정 d1219-1)
  DateTime get yesterday => DateTime(today.year, today.month, today.day - 1);
  int get yesterdayIndex => (todayIndex + 6) % 7;

  /// 루틴을 만들기 전 날은 표시할 운동이 없다
  bool get canMarkYesterday {
    final s = planStartedOn;
    return s == null || !yesterday.isBefore(DateTime(s.year, s.month, s.day));
  }

  void markYesterday(bool done) =>
      update(() => done ? extraWorkoutDays.add(_day(yesterday)) : extraWorkoutDays.remove(_day(yesterday)));

  void dropStaleSession() => update(() => session = null);

  /// 오늘 운동(체크·추가한 운동·완료)·먹은 끼니와 진행 중인 운동을 폰에 저장한다. 새로고침·앱 종료에도 남게 (리뷰 12/06 #1)
  /// 둘러보기(게스트)는 저장하지 않는다는 안내대로 지운다
  Future<void> saveWorkout() async {
    final p = await SharedPreferences.getInstance();
    if (isGuest) {
      for (final k in const ['workoutDay', 'workoutDone', 'checked', 'checkedAdded', 'addedExercises', 'session', 'finishedSession', 'eatenMeals', 'eatenFoods', 'mealPostsToday']) {
        await p.remove(k);
      }
      return;
    }
    await p.setString('workoutDay', _day(stateDay));
    await p.setBool('workoutDone', workoutDone);
    await p.setStringList('checked', checked.toList());
    await p.setStringList('checkedAdded', checkedAdded.toList());
    await p.setStringList('addedExercises', addedExercises);
    // 오늘 '먹었어요'를 누른 끼니와 양. 새로고침해도 오늘 칼로리·목표 체크가 풀리지 않게 (리뷰 12/05 #1)
    await p.setStringList('eatenMeals', [for (final m in eatenMeals) '$m|${eatenAmount(m)}']);
    await p.setString('eatenFoods', jsonEncode({for (final e in eatenFoods.entries) e.key: [for (final f in e.value) f.toJson()]}));
    // 오늘 올린 식단 글(기록만 한 글 포함). 새로고침해도 목록·끼니 체크·연속 기록이 풀리지 않게 (리뷰 12/10 #4)
    await p.setString('mealPostsToday', jsonEncode([for (final m in mealPosts) if (m.isToday) m.toJson()]));
    if (session == null) {
      await p.remove('session');
    } else {
      await p.setString('session', jsonEncode(session!.toJson()));
    }
    if (finishedSession == null) {
      await p.remove('finishedSession');
    } else {
      await p.setString('finishedSession', jsonEncode(finishedSession!.toJson()));
    }
  }

  /// 보낸 것이 아직 회원 폰으로 가지 않는 실제 선생님 계정인지. 서버에 연결하면 지운다 (리뷰 12/30 #5)
  bool get sendsStayHere => AuthService.signedIn && role == 'trainer';

  Map<String, Object?> _routinesJson() {
    Map<String, Object?> weeks(Map<String, Map<DateTime, PtRoutine>> all) =>
        {for (final e in all.entries) e.key: [for (final r in e.value.values) r.toJson()]};
    return {
      'drafts': weeks(routineDrafts),
      'sent': weeks(sentRoutines),
      'prefs': {for (final e in _routinePrefs.entries) e.key: e.value.toJson()},
      'class': {for (final e in classRoutines.entries) e.key: e.value.toJson()},
      'classPrefs': {for (final e in _classPrefs.entries) e.key: e.value.toJson()},
      'notice': routineNotice,
      'noticeWeek': routineNoticeWeek?.toIso8601String(),
    };
  }

  /// 저장한 값이 깨졌으면 루틴만 비워 둔다
  void _loadRoutines(SharedPreferences p) {
    final s = p.getString('ptRoutines');
    if (s == null) return;
    resetRoutines();
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      Map<String, T> each<T>(String key, T Function(Map<String, dynamic>) read) =>
          {for (final e in (j[key] as Map<String, dynamic>).entries) e.key: read(e.value as Map<String, dynamic>)};
      Map<String, Map<DateTime, PtRoutine>> weeks(String key) => {
            for (final e in (j[key] as Map<String, dynamic>).entries)
              e.key: {for (final r in (e.value as List).map((r) => PtRoutine.fromJson(r as Map<String, dynamic>))) r.week: r},
          };
      sentRoutines.addAll(weeks('sent'));
      routineDrafts.addAll(weeks('drafts'));
      // 보낸 뒤 고치지 않은 루틴은 보낸 것과 같은 것으로 본다
      for (final MapEntry(key: m, value: mine) in routineDrafts.entries) {
        mine.updateAll((week, r) {
          final sent = sentRoutines[m]?[week];
          return sent != null && jsonEncode(sent.toJson()) == jsonEncode(r.toJson()) ? sent : r;
        });
      }
      _routinePrefs.addAll(each('prefs', RoutinePrefs.fromJson));
      classRoutines.addAll(each('class', ClassRoutine.fromJson));
      _classPrefs.addAll(each('classPrefs', ClassPrefs.fromJson));
      routineNotice = j['notice'] as String;
      routineNoticeWeek = DateTime.tryParse(j['noticeWeek'] as String? ?? '');
    } catch (_) {
      resetRoutines();
    }
  }

  /// 폰에 저장한 임시 저장 일지와 보낸 일지를 읽는다. 저장한 값이 깨졌으면 그것만 건너뛴다
  void _loadLogs(SharedPreferences p) {
    try {
      if (p.getString('logDrafts') case final s?) {
        final saved = jsonDecode(s) as Map<String, dynamic>;
        logDrafts
          ..clear()
          ..addAll({for (final e in saved.entries) e.key: LogDraft.fromJson(e.value as Map<String, dynamic>)});
      }
    } catch (_) {}
    try {
      if (p.getString('sentLogs') case final s?) {
        final saved = jsonDecode(s) as Map<String, dynamic>;
        sentLogs
          ..clear()
          ..addAll({
            for (final e in saved.entries) e.key: [for (final l in e.value as List) WorkoutLog.fromJson(l as Map<String, dynamic>)],
          });
      }
    } catch (_) {}
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    role = p.getString('role') ?? role;
    entered = p.getBool('entered') ?? entered;
    trainerSeesMember = p.getBool('trainerSeesMember') ?? false;
    consented = p.getBool('consented') ?? consented;
    consentedAt = DateTime.tryParse(p.getString('consentedAt') ?? '');
    planOutdated = p.getBool('planOutdated') ?? planOutdated;
    planMade = p.getBool('planMade') ?? planMade;
    planStartedOn = DateTime.tryParse(p.getString('planStartedOn') ?? '');
    planPeriod = p.getString('planPeriod') ?? planPeriod;
    // 기간을 적어 두지 않던 예전 버전에서 만든 것은 오늘부터 센다
    planPeriodFrom = DateTime.tryParse(p.getString('planPeriodFrom') ?? '') ?? (planMade ? today : null);
    consentedAccounts
      ..clear()
      ..addAll(p.getStringList('consentedAccounts') ?? const []);
    marketingOptIn = p.getBool('marketingOptIn') ?? marketingOptIn;
    marketingAccounts
      ..clear()
      ..addAll(p.getStringList('marketingAccounts') ?? const []);
    // 로그인 창에 나간 사이 앱이 닫혀도 만들던 식단·루틴으로 이어 간다 (리뷰 11/05 #6)
    continueToGenerate = p.getBool('continueToGenerate') ?? continueToGenerate;
    continueToPtCode = p.getBool('continueToPtCode') ?? continueToPtCode;
    // 동의를 마치지 않은 채 앱이 꺼졌으면 로그인하지 않은 상태로 본다 (리뷰 10/29 #1)
    if (role != 'guest' && !consented) role = 'guest';
    final f = p.getStringList('profile');
    if (f != null && f.length == 18) {
      sex = f[0];
      height = f[1];
      age = f[2];
      weight = f[3];
      muscle = f[4];
      muscleUnknown = f[5] == 'true';
      bodyFat = f[6];
      bodyFatUnknown = f[7] == 'true';
      goal = f[8];
      calorieCalculated = f[9] == 'true';
      currentIntensity = f[10];
      desiredIntensity = f[11];
      place = f[12];
      // 예전 저장값(맨몸 / 밴드·덤벨)도 이어 받는다
      if (f[13] == '밴드·덤벨') homeGear = ['덤벨', '밴드'];
      noise = f[14];
      minutes = f[15];
      daysPerWeek = f[16];
      allergyNote = f[17];
      // 예전 버전이 적지도 않은 예시 값을 저장해 둔 것은 빈칸으로 되돌린다 (리뷰 12/26 #3)
      if (!calorieCalculated && !planMade && (sex: sex, height: height, age: age, weight: weight) == exampleBody) {
        sex = height = age = weight = '';
      }
    }
    homeGear = p.getStringList('homeGear') ?? homeGear;
    bodyFatUnit = p.getString('bodyFatUnit') ?? bodyFatUnit;
    weeklyBudget = p.getInt('weeklyBudget');
    budgetSnack = p.getBool('budgetSnack') ?? budgetSnack;
    restSound = p.getBool('restSound') ?? restSound;
    hideWeightChart = p.getBool('hideWeightChart') ?? hideWeightChart;
    restMode = p.getBool('restMode') ?? restMode;
    restModeExpired = p.getBool('restModeExpired') ?? restModeExpired;
    restModeFrom = DateTime.tryParse(p.getString('restModeFrom') ?? '');
    _expireRestMode();
    pushOn = p.getBool('pushOn') ?? pushOn;
    if (p.getInt('pushMinutes') case final m?) pushTime = TimeOfDay(hour: m ~/ 60, minute: m % 60);
    ptEnded = p.getBool('ptEnded') ?? ptEnded;
    ptFinishedAt = DateTime.tryParse(p.getString('ptFinishedAt') ?? '') ?? ptFinishedAt;
    for (final e in p.getStringList('ptLeft') ?? const <String>[]) {
      final at = e.lastIndexOf('|');
      final n = at > 0 ? int.tryParse(e.substring(at + 1)) : null;
      if (n != null) ptLeft[e.substring(0, at)] = n;
    }
    lastLoginProvider = p.getString('lastLoginProvider') ?? lastLoginProvider;
    favorites.addAll(p.getStringList('favorites') ?? const []);
    for (final s in p.getStringList('lastWeights') ?? const <String>[]) {
      final at = s.lastIndexOf('|');
      if (at > 0) lastWeights[s.substring(0, at)] = s.substring(at + 1);
    }
    allergies = p.getStringList('allergies') ?? allergies;
    painAreas = p.getStringList('painAreas') ?? painAreas;
    extraWorkoutDays
      ..clear()
      ..addAll(p.getStringList('extraWorkoutDays') ?? const []);
    mealRecordDays
      ..clear()
      ..addAll(p.getStringList('mealRecordDays') ?? const []);
    // 바로 위에서 쉬기 모드가 끝나며 더한 날이 있을 수 있어 비우지 않는다
    restModeDays.addAll(p.getStringList('restModeDays') ?? const []);
    earnedBadges
      ..clear()
      ..addAll(p.getStringList('earnedBadges') ?? const []);
    firstLogSeen = p.getBool('firstLogSeen') ?? firstLogSeen;
    dataOwner = p.getString('dataOwner');
    _loadLogs(p);
    _loadRoutines(p);
    weightLogs = [
      for (final s in p.getStringList('weightLogs') ?? <String>[])
        ?WeightLog.parse(s, today),
    ];
    workoutHistory.clear();
    for (final s in p.getStringList('workoutHistory') ?? const <String>[]) {
      try {
        if (WorkoutRecord.fromJson(jsonDecode(s)) case final r?) workoutHistory[_day(r.day)] = r;
      } catch (_) {} // 한 줄이 깨져도 나머지는 살린다
    }
    // 오늘 체크·완료·먹은 끼니는 같은 날에만 이어 받는다. 날짜가 바뀌면 빈 채로 시작하고, 완료한 운동은 그 날짜의 기록으로 남긴다 (리뷰 12/19 #1)
    stateDay = DateTime.now();
    final savedDay = p.getString('workoutDay');
    if (savedDay != null && savedDay != _day(stateDay) && (p.getBool('workoutDone') ?? false)) extraWorkoutDays.add(savedDay);
    // 식단을 기록한 채 앱을 닫고 다음 날 열어도 그날이 연속 기록에 남게
    if (savedDay != null && savedDay != _day(stateDay)) {
      final posted = (p.getString('mealPostsToday') ?? '[]') != '[]';
      if (posted || (p.getStringList('eatenMeals') ?? const <String>[]).isNotEmpty) mealRecordDays.add(savedDay);
    }
    if (savedDay == _day(stateDay)) {
      workoutDone = p.getBool('workoutDone') ?? workoutDone;
      // 예전 버전은 순서(번호)로 저장했다. 지금 루틴의 이름으로 바꿔 읽는다
      final items = todayWorkout.items;
      for (final s in p.getStringList('checked') ?? const <String>[]) {
        final i = int.tryParse(s);
        if (i == null) {
          checked.add(s);
        } else if (i >= 0 && i < items.length) {
          checked.add(items[i].name);
        }
      }
      checkedAdded.addAll(p.getStringList('checkedAdded') ?? const []);
      addedExercises.addAll((p.getStringList('addedExercises') ?? const <String>[]).where((n) => !addedExercises.contains(n)));
      for (final e in p.getStringList('eatenMeals') ?? const <String>[]) {
        final at = e.lastIndexOf('|');
        if (at <= 0) continue;
        eatenMeals.add(e.substring(0, at));
        eatenAmounts[e.substring(0, at)] = e.substring(at + 1);
      }
      try {
        final saved = jsonDecode(p.getString('eatenFoods') ?? '{}') as Map<String, dynamic>;
        eatenFoods.addAll({
          for (final e in saved.entries) e.key: [for (final f in e.value as List) EatenFood.fromJson(f as Map<String, dynamic>)],
        });
      } catch (_) {}
      try {
        final today = [for (final j in jsonDecode(p.getString('mealPostsToday') ?? '[]') as List) MealPost.fromJson(j as Map<String, dynamic>)];
        if (today.isNotEmpty) {
          mealPosts
            ..removeWhere((m) => m.isToday)
            ..insertAll(0, today);
        }
      } catch (_) {}
    }
    final usedMonth = p.getString('aiUsedMonth');
    if (usedMonth != null) aiUsed = usedMonth == _month(DateTime.now()) ? p.getInt('aiUsed') ?? aiUsed : 0;
    // 진행 중인 운동은 날짜와 상관없이 이어 받는다. 다음 날이면 앱을 열 때 기록할지 묻는다 (결정 d1206-1, staleSession)
    final saved = p.getString('session');
    if (saved != null) {
      try {
        session = WorkoutSession.fromJson(jsonDecode(saved));
      } catch (_) {
        session = null;
      }
    }
    finishedSession = null;
    if (savedDay == _day(stateDay)) {
      try {
        finishedSession = WorkoutSession.fromJson(jsonDecode(p.getString('finishedSession') ?? 'null'));
      } catch (_) {}
    }
    // 예전 버전은 완료한 운동도 '진행 중'으로 저장했다. 같은 규칙으로 닫는다 (리뷰 12/20 #1)
    if (session != null && (p.getBool('workoutDone') ?? false) && _day(session!.startedAt) == savedDay) {
      if (savedDay == _day(stateDay)) finishedSession = session;
      session = null;
    }
  }
}
