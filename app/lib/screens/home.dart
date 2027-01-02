import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../logic/pt_booking.dart';
import '../routes.dart';
import '../state/demo_state.dart';
import '../state/main_tabs.dart';
import '../theme/app_theme.dart';
import 'logbook.dart';
import 'meal.dart';
import '../config.dart';
import '../widgets/common.dart';
import '../widgets/pt_cards.dart';
import '../widgets/streak_week.dart';
import '../widgets/weight_sheet.dart';
import 'onboarding.dart';

/// S07 홈
class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final target = demo.tdee.target;
    final today = demo.todayWorkout;
    final goals = [
      ('식단 1끼 기록하기', demo.mealPostedToday, () => Navigator.pushNamed(context, Routes.mealPost)),
      // 쉬는 날에는 끝낼 방법이 없는 목표라 뺀다 (리뷰 11/06 #3)
      if (!today.isRest) ('오늘 운동 완료', demo.workoutDone, () => demo.update(() => demo.tab = 2)),
    ];
    if (demo.isGuest) return _guestHome(context, target, today);
    if (demo.role == 'trainer') return _trainerHome();
    return TabBody(children: [
      H1(demo.greeting),
      PlanExampleBanner(onMake: () => openPlanMaker(context)),
      // 확정된 다음 수업을 홈 맨 위에. 없으면 안 보인다 (리뷰 11/19 #5)
      if (demo.role == 'member' && !demo.ptEnded) _NextLessonCard(),
      // 선생님이 취소한 수업을 모르고 센터에 오지 않게 홈 맨 위에 (리뷰 11/23 #1)
      if (demo.role == 'member')
        // 보강 수업까지 취소됐으면 그 보강의 취소 카드 하나만 (리뷰 11/26 #3)
        for (final b in demo.ptTrainerCancelledAhead(demo.memberName, DateTime.now()))
          if (demo.ptMakeupRedone(b, DateTime.now()) == null)
            // 보강을 신청했거나 잡았으면 할 일이 끝난 것처럼 주황 대신 기본 색과 보강 소식으로 (리뷰 11/26 #2)
            if (demo.ptMakeupOf(b, DateTime.now()) case final m?)
              HighlightCard(
                icon: Icons.event_available_outlined,
                eyebrow: '보강',
                title: '선생님이 취소한 ${ptWhen(b.start)} 수업',
                subtitle: ptMakeupNote(m, DateTime.now()),
                onTap: () => demo.openPtTab('수업 예약'),
              )
            else
              HighlightCard(
                icon: Icons.event_busy_outlined,
                tone: HighlightTone.caution,
                eyebrow: '수업 취소',
                title: '선생님이 수업을 취소했어요',
                subtitle: '${ptTrainerCancelText(b)} · 눌러서 보강 신청',
                onTap: () {
                  // 예약 화면에서 [보강 신청하기]를 다시 찾지 않게 바로 보강 고르기로 (디자인 리뷰 11/24 #1)
                  demo.ptMakeupStart = b;
                  demo.openPtTab('수업 예약');
                },
              ),
      // PT 탭을 열지 않아도 신청이 안 된 것을 알게 (리뷰 01/02-2 #2)
      if (demo.role == 'member' && !demo.ptEnded)
        for (final b in demo.ptMissedAhead(demo.memberName, DateTime.now()))
          if (ptMissText(b, DateTime.now()) case (final title, final body))
            HighlightCard(
              icon: Icons.event_busy_outlined,
              tone: HighlightTone.caution,
              eyebrow: '수업 신청',
              title: title,
              subtitle: body,
              onTap: () => demo.openPtTab('수업 예약'),
            ),
      // PT가 끝난 날과 무료가 끝나기 하루 전에 알린다. 푸시를 붙이기 전까지 홈 맨 위 카드로 (결정 d1121-1)
      if (demo.ptEndNoticeNow case final n?)
        HighlightCard(
          icon: Icons.notifications_none,
          tone: HighlightTone.caution,
          title: n.title,
          subtitle: n.body,
          // 무료가 끝나기 전날 알림은 구독 화면으로, 끝난 날 알림은 영상을 저장할 수 있는 운동일지로 (리뷰 11/23 #6)
          onTap: n.toSubscribe
              ? () => Navigator.pushNamed(context, Routes.subscribe)
              : () => demo.openPtTab('운동일지'),
        ),
      // 연속 기록은 작은 한 줄로, 오늘의 작은 목표를 맨 위로 (결정 dd1029-home-order)
      // 7일 동그라미도 같은 줄 안에 넣어 한 덩어리·누를 곳 하나로 (디자인 리뷰 12/07 #1)
      LineRow(
        onTap: () => openRecords(context),
        left: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          NameNoteRow(
            name: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.local_fire_department, size: scaledIcon(context, 20, max: 32), color: AppColors.streakFire),
              const SizedBox(width: AppSpace.s),
              // 기록이 없는데 '연속 0일째'라고 하지 않는다
              Text(demo.streak == 0 ? '오늘부터 시작해요' : '연속 ${demo.streak}일째', style: AppText.bodyStrong),
            ]),
            // 오늘 기록했는지는 아래 동그라미로 보인다
            note: demo.restMode ? '쉬기 모드 중' : '',
          ),
          StreakWeek(),
        ]),
        showArrow: true,
      ),
      // 쉬기 모드가 기간이 다 돼 꺼졌으면 말없이 끄지 않고 알린다 (리뷰 12/27 #2)
      if (demo.restModeExpired) ...[
        const SizedBox(height: AppSpace.s),
        NoticeCard(
          title: '쉬기 모드가 끝났어요',
          body: '최대 ${AppConfig.restModeMaxDays}일이 지나 꺼졌어요. 더 쉬어야 하면 내 정보에서 다시 켤 수 있어요.',
          action: AppButton('확인', kind: ButtonKind.soft, onPressed: () => demo.update(() => demo.restModeExpired = false)),
        ),
      ],
      // 쉬는 동안에는 목표로 재촉하지 않는다 (결정 d1106-4)
      if (demo.restMode) ...[
        // 위 구분선에 붙지 않게 (디자인 리뷰 11/07 #6)
        const SizedBox(height: AppSpace.s),
        NoticeCard(
          title: '쉬는 중이에요',
          body: '연속 기록은 그대로 유지돼요.',
          action: AppButton('쉬기 모드 끄기', kind: ButtonKind.soft, onPressed: () => demo.setRestMode(false)),
        ),
      ] else ...[
        const H2('오늘의 작은 목표', icon: Icons.flag_outlined),
        for (final g in goals)
          _GoalRow(g.$1, done: g.$2, onTap: g.$2 ? null : g.$3),
        _WeightGoal(),
      ],
      const SizedBox(height: AppSpace.l),
      if (demo.role == 'member')
        AppCard(
          accent: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Muted(demo.missionTitle(demo.memberName, DateTime.now()), bottom: AppSpace.xxs),
            WordText(demo.missions[demo.memberName] ?? '아직 미션이 없어요'),
            if (demo.missions[demo.memberName] != null)
              if (demo.missionSentText(demo.memberName) case final sent?) Muted(sent, top: AppSpace.xxs, bottom: 0),
          ]),
        ),
      _TodayKcalCard(target),
      const H2('오늘 식단', icon: Icons.restaurant_outlined),
      _TodayMealRows(),
      const H2('오늘 운동', icon: Icons.fitness_center),
      _TodayWorkoutCard(today),
      const Disclaimer(),
    ]);
  }

  /// 선생님 전용 홈: 오늘 일지 쓸 회원과 이번 주 미션을 먼저 보여 준다 (결정 d1030-1)
  Widget _trainerHome() {
    return TabBody(children: [
      H1(demo.greeting),
      PtMemberCancelCards(),
      // 답할 신청을 홈에서 바로 보게 (PT 예약 위치 B, 선생님 쪽)
      PtWaitingCard(onTap: () => demo.openTrainerTab('수업 일정')),
      if (demo.activeMembers.isEmpty) ...[
        const Muted('연결된 회원이 없어요. 초대 코드를 만들어 보세요.'),
        AppButton('초대 코드 만들기', onPressed: () => demo.openTrainerTab('회원·일지')),
      ] else ...[
      const H2('일지 쓸 회원', icon: Icons.edit_note_outlined),
      for (final m in demo.activeMembers) MemberLogRow(m),
      const SizedBox(height: AppSpace.l),
      const ClassEntryCard(),
      const RoutineEntryCard(),
      const H2('이번 주 미션', icon: Icons.emoji_events_outlined),
      for (final m in demo.activeMembers)
        LineRow(
          // 누른 회원을 미리 골라 다른 회원의 미션을 바꾸지 않게 (리뷰 11/07 #6)
          onTap: () {
            demo.missionMember = m;
            demo.missionScroll = true;
            demo.openTrainerTab('회원·일지');
          },
          // 화살표가 같은 줄에 서게 미션 글은 왼쪽 칸 안에서 오른쪽으로 붙인다. 큰 글씨면 이름 아래 왼쪽으로 (디자인 리뷰 12/08 #4)
          left: NameNoteRow(
            name: Text(m, style: AppText.bodyStrong),
            note: demo.missions[m] ?? '아직 없어요',
            gap: AppSpace.m,
            noteAlign: TextAlign.right,
          ),
          showArrow: true,
        ),
      AppButton('회원 관리·초대 코드', kind: ButtonKind.soft, onPressed: () => demo.openTrainerTab('회원·일지')),
      ],
    ]);
  }

  /// 게스트 홈: 기록·목표 대신 내 칼로리와 예시 식단·운동만 보여 준다.
  Widget _guestHome(BuildContext context, int target, WorkoutDay today) {
    return TabBody(children: [
      H1(demo.greeting),
      const GuestBanner(),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (demo.calorieCalculated) ...[
            const Text('내 칼로리', style: AppText.bodyStrong),
            const SizedBox(height: AppSpace.s),
            const Muted('하루에 쓰는 칼로리', bottom: AppSpace.xxs),
            BigNumber(kcalText(demo.tdee.tdee)),
            const SizedBox(height: AppSpace.s),
            Muted('${demo.goal} 목표 칼로리', bottom: AppSpace.xxs),
            BigNumber(kcalText(target)),
          ],
          AppButton(demo.calorieCalculated ? '다시 계산하기' : '내 칼로리 계산하기',
              top: demo.calorieCalculated ? AppSpace.m : 0,
              kind: demo.calorieCalculated ? ButtonKind.soft : ButtonKind.primary,
              onPressed: () => Navigator.pushNamed(context, Routes.body)),
          if (demo.calorieCalculated) AppButton('식단·운동 루틴 만들기', onPressed: () => openPlanMaker(context)),
        ]),
      ),
      const H2('예시 식단', icon: Icons.restaurant_outlined),
      _TodayMealRows(),
      const H2('예시 운동', icon: Icons.fitness_center),
      _TodayWorkoutCard(today),
      const Disclaimer(text: '예시 식단과 운동 루틴은 의료 조언이 아닙니다.'),
    ]);
  }
}

/// 오늘 먹은 칼로리. 아래 끼니의 동그라미를 누르면 고리가 차오른다
class _TodayKcalCard extends StatelessWidget {
  const _TodayKcalCard(this.target);
  final int target;

  @override
  Widget build(BuildContext context) {
    final eaten = demo.todayEatenKcal;
    final over = eaten > target;
    return AppCard(
      child: Row(children: [
        ProgressRing(
          eaten / target,
          size: scaledIcon(context, 76, max: 110),
          child: RollingNumber((eaten / target * 100).round(), builder: (v) => Text('$v%', style: AppText.bodyStrongAccent)),
        ),
        const SizedBox(width: AppSpace.l),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Muted('오늘 먹은 칼로리', bottom: AppSpace.xxs),
            RollingNumber(
              eaten,
              builder: (v) => Text.rich(TextSpan(children: [
                TextSpan(text: formatNumber(v), style: AppText.number),
                TextSpan(text: ' / ${kcalText(target)}'),
              ])),
            ),
            // 목표를 넘으면 고리만 꽉 차지 않게 한 줄로 알린다 (겁주지 않는 말투, 리뷰 10/30 #7)
            if (over) Muted('${kcalText(eaten - target)} 더 드셨어요. 내일은 조금 가볍게!', bottom: 0),
          ]),
        ),
      ]),
    );
  }
}

/// 오늘 식단 줄. 누르면 식단 탭으로 가고, 오른쪽 동그라미를 누르면 바로 먹은 것으로 기록한다 (디자인 리뷰 10/29 #2)
class _TodayMealRows extends StatelessWidget {
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다 (리뷰 12/26 #1)
  // ignore: prefer_const_constructors_in_immutables
  _TodayMealRows();

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final m in demo.todayMeals)
          LineRow(
            rightBelowOnLargeText: true,
            showArrow: demo.isGuest,
            hasControl: !demo.isGuest,
            onTap: () => demo.update(() => demo.tab = 1),
            left: LeadRow(IconBadge.meal(m.title), TitleNote(m.title, _foodsShort(m), strong: true)),
            right: demo.isGuest
                ? Text(kcalText(m.kcal), style: AppText.bodyStrong)
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(kcalText(m.kcal), style: AppText.bodyStrong),
                    CheckButton(demo.eatenMeals.contains(m.title) || demo.postedToday(m.title),
                        tooltip: '${m.title} 먹었어요', onPressed: () => openOrLogMeal(context, m)),
                  ]),
          ),
      ]);
}

/// 홈에서는 두 가지만 적어 한 줄로. 나머지는 식단 탭에 있다
String _foodsShort(Meal m) =>
    m.foods.take(2).map((f) => f.name).join(' · ') + (m.foods.length > 2 ? ' 외\u00A0${m.foods.length - 2}' : '');

/// 오늘 운동 카드. 누르면 운동 탭으로 간다
class _TodayWorkoutCard extends StatelessWidget {
  const _TodayWorkoutCard(this.today);
  final WorkoutDay today;

  @override
  Widget build(BuildContext context) => AppCard(
        showArrow: true,
        onTap: () => demo.update(() => demo.tab = 2),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(today.title, style: AppText.bodyStrong),
          // 쉬는 날은 '0종목'이 아니라 쉬는 날 안내, '외'는 3개 이상일 때만 (리뷰 10/30 #4)
          if (today.isRest || today.items.isEmpty)
            const Muted('가벼운 걷기 30분 추천', bottom: 0)
          else ...[
            Muted('${today.items.length}종목', bottom: AppSpace.s),
            // 좁은 폰에서 줄이 넘어가도 그림끼리 붙지 않게
            Wrap(spacing: AppSpace.s, runSpacing: AppSpace.s, children: [for (final e in today.items) ExerciseThumb(e.name)]),
          ],
        ]),
      );
}

/// 홈의 '다음 수업' 카드. 회색 일지 카드와 헷갈리지 않게 청록 테두리와 달력 아이콘 (리뷰 11/19 #5)
class _NextLessonCard extends StatelessWidget {
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다 (리뷰 12/26 #1)
  // ignore: prefer_const_constructors_in_immutables
  _NextLessonCard();

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final next = (demo.ptBookings
            .where((b) => b.member == demo.memberName && ptStatusAt(b, now) == PtStatus.approved && b.start.isAfter(now))
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start)))
        .firstOrNull;
    if (next == null) return const SizedBox.shrink();
    return HighlightCard(
      icon: Icons.calendar_month_outlined,
      eyebrow: '다음 수업',
      title: ptWhen(next.start),
      subtitle: '예약 확정 · 남은 PT ${demo.ptLeft[demo.memberName] ?? 0}회',
      // PT 탭의 '수업 예약'으로 바로 간다 (결정 A)
      onTap: () => demo.openPtTab('수업 예약'),
    );
  }
}

/// 오늘의 작은 목표의 '이번 주 몸무게 기록'. 적었으면 숫자와 지난번과의 차이를 보여 주고, 눌러서 고칠 수 있다 (사용자 요청 2026-12-07)
/// 늘거나 줄었다고 칭찬·경고하지 않고 숫자만 (기획서 14번 원칙)
class _WeightGoal extends StatelessWidget {
  /// 값이 바뀌면 다시 그려지게 일부러 const가 아니다 (리뷰 12/26 #1)
  // ignore: prefer_const_constructors_in_immutables
  _WeightGoal();

  @override
  Widget build(BuildContext context) {
    final logs = demo.weightLogs;
    final done = demo.weightLoggedThisWeek && logs.isNotEmpty;
    String? note;
    if (done && demo.hideWeightChart) {
      // 통계에서 몸무게를 숨겼으면 홈에서도 숫자 없이. 숫자는 눌러서 고칠 때만 보인다 (결정 d1227-1)
      note = '완료';
    } else if (done) {
      note = '${formatKg(logs.last.kg)}kg';
      if (logs.length >= 2) {
        final diff = logs.last.kg - logs[logs.length - 2].kg;
        note += diff.abs() < 0.05 ? ' · 지난번과 같아요' : ' · 지난번보다 ${diff > 0 ? '+' : '−'}${formatKg(diff.abs())}kg';
      }
    }
    return _GoalRow('이번 주 몸무게 기록',
        done: done,
        note: note,
        onTap: () => showWeightSheet(context),
        right: done ? Text('고치기', style: AppText.bodyStrongAccent) : null);
  }
}

/// 오늘의 작은 목표 한 줄: 체크 동그라미 + 이름(+ 회색 한 줄). 끝낸 목표는 화살표 없이 오른쪽 글자만 (디자인 리뷰 12/07 #2)
class _GoalRow extends StatelessWidget {
  const _GoalRow(this.title, {required this.done, this.note, this.onTap, this.right});
  final String title;
  final bool done;
  final String? note;
  final VoidCallback? onTap;
  final Widget? right;

  @override
  Widget build(BuildContext context) => LineRow(
        onTap: onTap,
        // 큰 글씨에서 '완료'와 겹쳐 넘치지 않게 (디자인 리뷰 11/12 #3)
        rightBelowOnLargeText: true,
        left: LeadRow(CheckCircle(done), note == null
                ? WordText(title)
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [WordText(title), Muted(note!, bottom: 0)])),
        right: right,
        showArrow: !done,
      );
}
