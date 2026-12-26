import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../logic/intensity.dart';
import '../logic/routine.dart';
import '../routes.dart';
import '../state/workout_session.dart';
import '../state/demo_state.dart';
import '../state/main_tabs.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/stale_session.dart';
import 'onboarding/result.dart';
import '../widgets/exercise_figure.dart';

/// S11 운동
class WorkoutTab extends StatefulWidget {
  const WorkoutTab({super.key});

  @override
  State<WorkoutTab> createState() => _WorkoutTabState();
}

class _WorkoutTabState extends State<WorkoutTab> {
  int weekday = demo.todayIndex; // 처음에는 오늘 요일 칸 (리뷰 12/05 #2)
  int _openedOn = demo.todayIndex;

  void _finish() {
    if (demo.isGuest) {
      requireLogin(context, '운동 완료와 연속 기록은 로그인한 뒤부터 쌓여요. 기록은 지금 이 폰에만 저장돼요.');
      return;
    }
    // 자정이 지났으면 어제 루틴에서 체크한 것이라 오늘 루틴과 견주지 않는다
    if ((demo.dayChanged ? demo.checked : demo.checkedToday).isEmpty && demo.checkedAdded.isEmpty) {
      toast(context, '체크한 종목이 없어요. 종목을 체크해 주세요');
      return;
    }
    // 12시 전에 체크해 두고 12시가 지나 눌렀으면 어제 운동이다 (리뷰 12/20 #3)
    if (demo.dayChanged) {
      final undo = demo.finishPastDay();
      toast(context, '어제 운동으로 기록했어요', actionLabel: '되돌리기', onAction: undo);
      return;
    }
    demo.update(demo.markWorkoutDone);
    // 실수로 눌렀으면 바로 되돌릴 수 있게 (리뷰 10/30 #1). 배지 문구는 실제로 7일째일 때만 (리뷰 10/30 #5)
    toast(context, '오늘 운동 완료! 연속 ${demo.streak}일째예요${demo.streak == 7 ? ' · 7일 연속 배지를 얻었어요' : ''}',
        actionLabel: '되돌리기', onAction: _undoFinish);
  }

  /// 깜빡한 어제 운동을 완료로 표시한다 (결정 d1219-1)
  Future<void> _finishYesterday() async {
    if (demo.isGuest) {
      requireLogin(context, '운동 완료와 연속 기록은 로그인한 뒤부터 쌓여요. 기록은 지금 이 폰에만 저장돼요.');
      return;
    }
    // 어제 하던 운동이 남아 있으면 세트 기록까지 정리하는 창에서 정한다
    if (await askStaleSession(context) || !mounted) return;
    demo.markYesterday(true);
    toast(context, '어제 운동으로 기록했어요', actionLabel: '되돌리기', onAction: () => demo.markYesterday(false));
  }

  void _undoFinish() => demo.update(demo.unmarkWorkoutDone);

  /// 잘못 추가한 운동을 빼고, 스낵바로 되돌릴 수 있게 한다 (리뷰 10/30 #2)
  void _removeAdded(String name) {
    final at = demo.addedExercises.indexOf(name);
    final wasChecked = demo.checkedAdded.contains(name);
    demo.update(() {
      demo.addedExercises.remove(name);
      demo.checkedAdded.remove(name);
    });
    toast(context, '${withObjectParticle(name)} 오늘 루틴에서 뺐어요',
        actionLabel: '되돌리기',
        onAction: () => demo.update(() {
              demo.addedExercises.insert(at.clamp(0, demo.addedExercises.length), name);
              if (wasChecked) demo.checkedAdded.add(name);
            }));
  }

  /// 운동 진행(S23)을 시작한다. 진행 중이던 운동이 있으면 이어서 한다.
  Future<void> _start(WorkoutDay day) async {
    // 어제 시작한 운동이 남아 있으면 이어 가기 전에 먼저 묻는다 (결정 d1206-1, 리뷰 12/11 #2)
    if (await askStaleSession(context) || !mounted) return;
    final rule = demo.intensityRule;
    // 운동 중에 나와서 추가한 운동도 이어서 할 때 목록 끝에 붙인다 (리뷰 12/06 #4)
    final running = demo.session;
    if (running != null) {
      final names = running.items.map((x) => x.originName).toSet();
      final added = [for (final x in _addedAsExercises(rule)) if (!names.contains(x.name)) x];
      if (added.isNotEmpty) {
        demo.update(() => running.items.addAll([
              for (final x in added) SessionExercise(x.name, x.amount, x.sets)..prefillKg(demo.lastWeights[x.name] ?? ''),
            ]));
      }
    }
    demo.session ??= WorkoutSession([
      for (final x in [...day.items, ..._addedAsExercises(rule)])
        SessionExercise(x.name, x.amount, x.sets)..prefillKg(demo.lastWeights[x.name] ?? ''),
    ], atHome: day.atHome);
    Navigator.pushNamed(context, Routes.session);
  }

  @override
  Widget build(BuildContext context) {
    // 켜 둔 채 날짜가 바뀌면 새 오늘 칸으로 (리뷰 12/19 #2)
    if (_openedOn != demo.todayIndex) weekday = _openedOn = demo.todayIndex;
    final day = demo.week[weekday];
    final isToday = weekday == demo.todayIndex;
    final isYesterday = weekday == demo.yesterdayIndex && demo.canMarkYesterday;
    // 어제 칸에서 완료를 표시할 수 있는 때
    final canFinishYesterday = isYesterday && !day.isRest;
    // 운동 직전에 한 손으로 바로 누르게 '운동 시작'은 화면 아래에 고정 (리뷰 10/30 #3)
    final showStart = isToday && !day.isRest && !demo.workoutDone;
    return Column(children: [
      Expanded(child: TabBody(children: [
      H1(demo.isGuest ? '예시 운동' : '운동'),
      PlanExampleBanner(onMake: () => openPlanMaker(context)),
      PlanOutdatedBanner(onRegenerate: () => openPlanMaker(context)),
      PlanPeriodBanner(onRegenerate: () => openPlanMaker(context)),
      if (demo.isGuest)
        const GuestBanner('로그인하면 내 운동 장소·장비·시간에 맞춘 루틴을 AI가 만들어요. 체크는 해 볼 수 있지만 저장되지 않아요.'),
      Muted(demo.conditionText),
      // 요일이 다음 주에 바뀌는 까닭을 알린다 (결정 d1205-1)
      if (demo.inFirstWeek)
        Muted('첫 주는 시작한 날부터 운동일을 넣었어요. 다음 주부터는 ${[for (final d in trainingDaysFor(demo.daysPerWeek)) dayLabels[d]].join('·')}요일에 운동해요.'),
      _IntensityGuide(),
      // 7일을 모두 보여 주고, 쉬는 날은 칩에 '휴식'으로 표시한다
      DayChips(
          // 오늘 칩에는 '오늘'을 붙인다 (리뷰 10/30 #6). 오늘은 실제 요일 칸 (리뷰 12/05 #2)
          labels: [
            for (var i = 0; i < 7; i++) '${dayLabels[i]}${demo.beforeStart(i) ? ' 시작 전' : (demo.week[i].isRest ? ' 휴식' : '')}',
          ],
          selected: weekday,
          today: demo.todayIndex,
          onSelect: (i) => setState(() => weekday = i)),
      H2(demo.place == '둘 다' && !day.isRest ? '${day.title} (${day.atHome ? '집' : '헬스장'})' : (demo.beforeStart(weekday) ? '시작 전' : day.title), top: 0),
      if (!day.isRest)
        Builder(builder: (_) {
          final rule = demo.intensityRule;
          final items = [...day.items, if (isToday) ..._addedAsExercises(rule)];
          return Muted('총 ${items.length}개 · 약 ${estimateMinutes(items, rule)}분');
        }),
      if (day.removed > 0)
        Muted('내 조건(${demo.place == '헬스장' ? '아픈 부위' : '장소·장비·소음·아픈 부위'})에 맞지 않는 운동 ${day.removed}개를 뺐어요.'),
      if (demo.beforeStart(weekday))
        AppCard(child: WordText('시작하기 전이에요. 첫 운동일은 ${dayLabels[demo.planStartedOn!.weekday - 1]}요일이에요.'))
      else if (day.isRest)
        const AppCard(child: WordText('쉬는 날이에요. 쉬는 날도 기록으로 인정돼요. 가벼운 걷기 30분을 추천해요.'))
      else
        for (var i = 0; i < day.items.length; i++)
          _ExerciseRow(
            name: day.items[i].name,
            amount: '${day.items[i].amount} × ${day.items[i].sets}세트',
            showCheck: isToday,
            // 한 운동만 체크로 보인다. 완료하면 잠그기만 한다 (리뷰 11/07 #2)
            checked: isToday && demo.checked.contains(day.items[i].name),
            onCheck: isToday && !demo.workoutDone
                ? () => demo.update(() => demo.checked.contains(day.items[i].name) ? demo.checked.remove(day.items[i].name) : demo.checked.add(day.items[i].name))
                : null,
          ),
      if (isToday)
        for (final name in demo.addedExercises)
          _ExerciseRow(
            name: name,
            amount: _addedAmount(name),
            checked: demo.checkedAdded.contains(name),
            onCheck: demo.workoutDone
                ? null
                : () => demo.update(() => demo.checkedAdded.contains(name) ? demo.checkedAdded.remove(name) : demo.checkedAdded.add(name)),
            onRemove: demo.workoutDone ? null : () => _removeAdded(name),
          ),
      // 완료한 뒤 추가하면 체크도 빼기도 못 하니 감춘다. '완료 취소'하면 다시 보인다 (디자인 리뷰 12/21 #1)
      // 일지 '+ 종목 추가'·운동 중 '+ 세트 추가'와 같은 연한 버튼으로 (디자인 리뷰 12/06 #1)
      // 추가한 운동은 늘 오늘 루틴에 들어간다. 어제 완료 버튼과 헷갈리는 칸에서는 감추고, 다른 요일에서는 이름으로 알린다 (디자인 리뷰 12/24 #2)
      if (!demo.workoutDone && !canFinishYesterday)
        AppButton(
          isToday ? '+ 운동 추가' : '+ 오늘 운동에 추가',
          kind: ButtonKind.soft,
          onPressed: () async {
            final picked = await Navigator.pushNamed(context, Routes.exercisePick);
            if (picked is List<String> && picked.isNotEmpty) {
              demo.update(() => demo.addedExercises.addAll(picked.where((n) => !demo.addedExercises.contains(n))));
              if (context.mounted) toast(context, '${picked.length}개 운동을 오늘 루틴에 추가했어요');
              setState(() => weekday = demo.todayIndex);
            }
          },
        ),
      if (demo.painAreas.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s),
          child: Muted('${demo.painAreas.join(', ')} 통증을 고르셨어요. 무리가 가는 운동은 AI가 루틴에서 빼고, 주의 표시를 해 둬요.'),
        ),
      if (isToday && !day.isRest)
        demo.workoutDone
            ? _WorkoutDoneCard('오늘 운동 완료', onUndo: _undoFinish, streak: demo.streak, onTap: () => openRecords(context))
            // 운동 시작이 먼저 보이게 작은 글씨 링크로 (결정 d1030-2), 회색 안내 글과 헷갈리지 않게 기본 버튼 색 (디자인 리뷰 12/06 #2)
            : Center(
                child: TextButton(
                  onPressed: _finish,
                  child: const Text('기록 없이 완료 체크만 하기'),
                ),
              ),
      if (canFinishYesterday)
        demo.didWorkoutOn(demo.yesterday)
            ? _WorkoutDoneCard('어제 운동 완료', onUndo: () => demo.markYesterday(false))
            : AppButton('어제 운동 완료로 표시', kind: ButtonKind.soft, onPressed: _finishYesterday),
      if (!isToday && !isYesterday && !day.isRest)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.sPlus),
          // 어제 칸에 버튼이 있을 때만 어제를 말한다 (디자인 리뷰 12/24 #3)
          child: Muted(demo.canMarkYesterday && !demo.week[demo.yesterdayIndex].isRest
              ? '운동 완료는 오늘(${dayLabels[demo.todayIndex]})과 어제(${dayLabels[demo.yesterdayIndex]}) 루틴에서만 누를 수 있어요.'
              : '운동 완료는 오늘(${dayLabels[demo.todayIndex]}) 루틴에서만 누를 수 있어요.'),
        ),
      const Disclaimer(),
      ])),
      if (showStart)
        BottomActionBar(
          child: AppButton(
              // 어제 남은 운동은 이어지지 않고 정리 창이 뜨니, 누를 때 무슨 일이 생기는지 글로 알린다 (디자인 리뷰 12/12 #2)
              demo.staleSession ? '어제 운동 정리하기' : (demo.session == null ? '운동 시작' : '이어서 하기'),
              top: 0,
              // 예시를 볼 때는 '만들기'가 먼저 보이게 연한 버튼으로. 하던 운동이 있으면 그대로 (디자인 리뷰 12/21 #4)
              kind: demo.showsExamplePlan && demo.session == null ? ButtonKind.soft : ButtonKind.primary,
              onPressed: () => _start(day)),
        ),
    ]);
  }
}

/// 오늘·어제 운동을 완료한 뒤의 카드. [streak]을 주면 연속 기록 안내도 보인다 (디자인 리뷰 12/24 #6)
class _WorkoutDoneCard extends StatelessWidget {
  const _WorkoutDoneCard(this.title, {required this.onUndo, this.streak, this.onTap});
  final String title;
  final VoidCallback onUndo;
  final int? streak;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.m),
        child: AppCard(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppText.bodyStrong),
            if (streak != null) ...[
              Muted('연속 $streak일째예요', bottom: AppSpace.xxs),
              const MoreLink('연속 기록 보기'),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: onUndo, child: const Text('완료 취소')),
            ),
          ]),
        ),
      );
}

/// 루틴 한 줄: 동그라미를 누르면 체크, 나머지를 누르면 운동 방법(S22)
class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.name, required this.amount, required this.checked, required this.onCheck, this.showCheck = true, this.onRemove});
  final String name;
  final String amount;
  final bool checked;
  final VoidCallback? onCheck;

  /// 체크할 수 있는 오늘 칸에서만 동그라미를 그린다 (디자인 리뷰 12/24 #1)
  final bool showCheck;

  /// 직접 추가한 운동만 뺄 수 있다
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final info = exerciseByName(name);
    final painHit = info == null ? const <String>[] : info.avoidFor.where(demo.painAreas.contains).toList();
    return LineRow(
      rightBelowOnLargeText: true,
      onTap: () => Navigator.pushNamed(context, Routes.exerciseDetail, arguments: name),
      left: Row(children: [
        // 손가락으로 누르기 쉽게 누르는 자리를 48px로 (디자인 리뷰 10/28 #1)
        if (showCheck) ...[
          InkWell(
            customBorder: const CircleBorder(),
            onTap: onCheck,
            child: SizedBox(width: 48, height: 48, child: Center(child: CheckCircle(checked))),
          ),
          const SizedBox(width: AppSpace.xs),
        ],
        ExerciseThumb(name),
        const SizedBox(width: AppSpace.sPlus),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            WordText(name), // 큰 글씨에서 단어 중간에 끊기지 않게 (디자인 리뷰 12/20 #3)
            if (painHit.isNotEmpty) PainTag(painHit),
          ]),
        ),
      ]),
      right: onRemove == null
          ? Muted(amount, bottom: 0)
          : Row(mainAxisSize: MainAxisSize.min, children: [
              Muted(amount, bottom: 0),
              IconButton(
                tooltip: '$name 빼기',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: const Icon(Icons.close, color: AppColors.textSub),
                onPressed: onRemove,
              ),
            ]),
    );
  }
}

/// 강도 안내: 무게 고르는 법과 휴식 시간 (기획서 6번 강도 규칙)
class _IntensityGuide extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final applied = effectiveIntensity(desired: demo.desiredIntensity, current: demo.currentIntensity);
    final rule = intensityRules[applied]!;
    // 평소엔 한 줄로 접어 두고 누르면 펼친다 (결정 d1030-3). 강도를 낮춰 시작한다는 안내는 늘 보인다
    return AppCard(
      child: FoldTile(
        title: WordText('강도 $applied · 세트 사이 휴식 ${rule.restText}', style: AppText.bodyStrong),
        subtitle: applied != demo.desiredIntensity
            ? Muted('지금 강도가 낮아서 첫 $rampUpWeeks주는 \'중\'으로 시작해요. 그다음 \'${demo.desiredIntensity}\'로 올려요.', bottom: 0)
            : null,
        children: [Muted('무게: 마지막 세트 뒤에 ${rule.repsInReserve} 더 할 수 있을 만큼', bottom: 0)],
      ),
    );
  }
}

/// 직접 추가한 운동도 강도 규칙으로 개수·세트를 정한다
List<Exercise> _addedAsExercises(IntensityRule rule) => [
      for (final n in demo.addedExercises)
        if (exerciseByName(n) case final info?) Exercise(n, targetFor(info, rule).$1, targetFor(info, rule).$2),
    ];

String _addedAmount(String name) {
  final rule = demo.intensityRule;
  final info = exerciseByName(name);
  if (info == null) return '';
  final (amount, sets) = targetFor(info, rule);
  return '$amount × $sets세트';
}
