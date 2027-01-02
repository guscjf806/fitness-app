import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/exercises.dart';
import '../logic/intensity.dart';
import '../logic/routine.dart';
import '../routes.dart';
import '../state/demo_state.dart';
import '../state/workout_session.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/exercise_figure.dart';
import '../widgets/rest_timer.dart';
import '../widgets/session_progress.dart';
import '../widgets/set_row.dart';

IntensityRule get _rule => demo.intensityRule;

/// S23 운동 진행: 종목별로 세트를 기록하고, 세트를 마치면 휴식 타이머가 뜬다.
class WorkoutSessionScreen extends StatefulWidget {
  const WorkoutSessionScreen({super.key});

  @override
  State<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends State<WorkoutSessionScreen> {
  int index = 0;
  Timer? ticker;

  /// 막 끝낸 운동. 화면이 닫히는 동안 '진행 중인 운동이 없어요'가 비치지 않게 (리뷰 12/20 #1)
  WorkoutSession? _finished;
  WorkoutSession get session => _finished ?? demo.session!;
  SessionExercise get current => session.items[index];

  /// 세트를 체크하거나 무게를 적을 때마다 폰에 저장한다 (리뷰 12/06 #1)
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    demo.saveWorkout();
  }

  @override
  void initState() {
    super.initState();
    // 운동 진행 화면에 있는 동안만 화면이 꺼지지 않게 (결정 d1028-screen-awake)
    WakelockPlus.enable().catchError((_) {});
    // 아픈 부위를 골랐으면 운동을 시작할 때 토스트로 한 번 알린다 (사용자 결정 2026-12-28)
    if (demo.painAreas.isNotEmpty && demo.session?.painTold == false) {
      demo.session!.painTold = true;
      demo.saveWorkout();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) toast(context, painToast(demo.painAreas));
      });
    }
    // 위쪽 경과 시간을 1초마다 새로 그린다
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) super.setState(() {});
    });
  }

  @override
  void dispose() {
    WakelockPlus.disable().catchError((_) {});
    ticker?.cancel();
    super.dispose();
  }

  String get elapsed {
    final s = DateTime.now().difference(session.startedAt).inSeconds;
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  /// 숫자가 이상해 완료하지 못한 세트. 고치면 알림이 사라진다 (리뷰 01/02 #5)
  SetEntry? _wrong;

  /// 완료한 세트의 숫자를 이상하게 고치고 칸을 나가면 완료를 풀고 알린다
  void _checkEdited(SetEntry set) {
    if (!mounted || !set.done || current.problemOf(set) == null) return;
    setState(() {
      set.done = false;
      _wrong = set;
    });
  }

  void _toggleSet(int i) {
    final set = current.sets[i];
    if (!set.done && current.problemOf(set) != null) {
      setState(() => _wrong = set);
      return;
    }
    setState(() {
      _wrong = null;
      set.done = !set.done;
    });
    if (set.done) HapticFeedback.lightImpact();
    final lastSet = index == session.items.length - 1 && current.sets.every((s) => s.done);
    if (set.done && !lastSet) showRestTimer(context, _rule.restSeconds);
  }

  /// 3. 운동 대체: 같은 부위이면서 내 조건에 맞고, 오늘 루틴에 없는 종목
  void _swap() {
    final info = exerciseByName(current.name);
    final names = session.items.map((x) => x.name).toSet();
    final options = [
      for (final e in exercises)
        if (info != null &&
            e.part == info.part &&
            !names.contains(e.name) &&
            exerciseAllowed(e,
                atHome: session.atHome, homeGear: demo.homeGear, quiet: demo.noise == '예', painAreas: demo.painAreas, beginner: isBeginner(demo.currentIntensity)))
          e,
    ];
    showAppSheet<void>(
      context,
      maxHeightFactor: .7,
      builder: (sheet) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SheetTitle('운동 대체'),
            Muted('내 조건에 맞는 ${info?.part ?? ''} 운동'),
            if (options.isEmpty) const Muted('바꿀 수 있는 운동이 없어요.'),
            for (final e in options)
              LineRow(
                onTap: () async {
                  // 체크한 세트가 있으면 사라진다고 먼저 묻는다 (리뷰 10/28 #1). 바뀐 이름이 바로 보여 알림은 띄우지 않는다
                  final doneCount = current.sets.where((s) => s.done).length;
                  if (doneCount > 0) {
                    // 체크한 세트가 지워지니 빨간 글씨로 (디자인 리뷰 11/02 #1)
                    final ok = await confirmDialog(sheet,
                        title: '기록한 $doneCount세트가 사라져요. 바꿀까요?', keepLabel: '그대로 두기', okLabel: '바꾸기', danger: true);
                    if (!ok || !sheet.mounted) return;
                  }
                  final before = current;
                  final at = index;
                  final (amount, sets) = targetFor(e, _rule);
                  setState(() => session.items[at] = SessionExercise(e.name, amount, sets)
                    ..originName = before.originName
                    ..prefillKg(demo.lastWeights[e.name] ?? ''));
                  Navigator.pop(sheet);
                },
                left: LeadRow(ExerciseFigureView(e.id, size: 44, radius: AppRadius.small), WordText(e.name)),
                right: Muted(e.equipment, bottom: 0),
                rightBelowOnLargeText: true,
              ),
          ]),
    );
  }

  /// 4. 순서 변경: 끌어서 순서를 바꾸고, 눌러서 그 운동으로 이동
  void _showList() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * .7),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.sheet, AppSpace.xl, AppSpace.sheet, AppSpace.xs),
                // 큰 글씨에서 제목이 끊기지 않게 개수는 아래 줄로 (디자인 리뷰 11/30 #1)
                child: const SheetTitle('오늘 운동 순서', bottom: 0),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sheet),
                child: Muted('총 ${session.items.length}개 · ${session.doneSets}/${session.totalSets}세트'),
              ),
              Flexible(
                child: ReorderableListView(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  onReorderItem: (from, to) {
                    final currentItem = current;
                    setSheet(() => session.items.insert(to, session.items.removeAt(from)));
                    setState(() => index = session.items.indexOf(currentItem));
                  },
                  children: [
                    for (var i = 0; i < session.items.length; i++)
                      ListTile(
                        key: ValueKey(session.items[i]),
                        selected: i == index,
                        selectedTileColor: AppColors.primarySoft,
                        // 연한 바탕에서 잘 읽히게 다른 '선택됨'과 같은 진한 청록 (디자인 리뷰 12/21 #2)
                        selectedColor: AppColors.primaryDark,
                        // 제목과 왼쪽 시작선을 맞춘다 (디자인 리뷰 11/30 #1)
                        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.sheet),
                        leading: ExerciseThumb(session.items[i].name),
                        title: WordText(session.items[i].name),
                        subtitle: Text('${session.items[i].sets.where((s) => s.done).length}/${session.items[i].sets.length}세트'),
                        trailing: ReorderableDragStartListener(
                          index: i,
                          // 잡는 자리를 48px로 (디자인 리뷰 11/04 #5)
                          child: SizedBox(width: 48, height: 48, child: Align(alignment: Alignment.centerRight, child: Icon(Icons.drag_handle, size: scaledIcon(sheet, 24, max: 40)))),
                        ),
                        onTap: () {
                          setState(() => index = i);
                          Navigator.pop(sheet);
                        },
                      ),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _finish() async {
    if (session.doneSets == 0) {
      toast(context, '체크한 세트가 없어요. 세트를 마치면 ✓를 눌러 주세요');
      return;
    }
    if (demo.isGuest) {
      requireLogin(context, '로그인하면 운동 기록이 쌓여요. 기록은 이 폰에만 저장돼요.');
      return;
    }
    // 일부만 했으면 끝내기 전에 묻고, 한 운동만 체크한다. 연속 기록은 인정 (결정 d1028-partial-finish)
    final doneNames = {for (final x in session.items) if (x.sets.any((s) => s.done)) x.originName};
    if (doneNames.length < session.items.length) {
      final ok = await confirmDialog(context,
          title: '${session.items.length}개 중 ${doneNames.length}개 했어요. 이대로 끝낼까요?',
          body: '체크한 운동만 완료로 기록돼요. 연속 기록은 그대로 이어져요.',
          keepLabel: '계속 하기',
          okLabel: '이대로 끝내기');
      if (!ok || !mounted) return;
    }
    // 어제 시작해 12시를 넘겨 끝냈으면 시작한 날의 기록으로. 오늘 완료·체크는 건드리지 않는다 (리뷰 12/20 #3)
    if (demo.staleSession) {
      demo.startNewDay();
      final s = _finished = session;
      final weights = {...demo.lastWeights};
      final had = demo.didWorkoutOn(s.startedAt);
      demo.keepStaleSession();
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      toastOn(messenger, '어제 운동으로 기록했어요',
          actionLabel: '되돌리기', onAction: () => demo.undoKeepSession(s, hadRecord: had, weights: weights));
      return;
    }
    final todayItems = demo.todayWorkout.items;
    _finished = session;
    demo.update(() {
      // 다음 운동에 미리 채울 무게
      for (final x in session.items) {
        final kg = x.sets.where((s) => s.done && s.kg.trim().isNotEmpty).lastOrNull?.kg.trim();
        if (kg != null) demo.lastWeights[x.name] = kg;
      }
      demo.markWorkoutDone();
      demo.checked.addAll([for (final x in todayItems) if (doneNames.contains(x.name)) x.name]);
      demo.checkedAdded.addAll(demo.addedExercises.where(doneNames.contains));
    });
    // 운동 탭의 완료 카드에서 연속 기록을 보고 '완료 취소'로 되돌린다
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    // 새로고침 등으로 진행 중인 운동이 없으면 빈 화면 대신 안내와 나가는 길 (리뷰 12/06 #1)
    if (demo.session == null && _finished == null) {
      return Scaffold(
        appBar: AppBar(),
        body: TabBody(children: [
          const Muted('진행 중인 운동이 없어요. 운동 탭에서 다시 시작해 주세요.'),
          AppButton('운동 탭으로', onPressed: () {
            demo.update(() => demo.tab = 2);
            Navigator.pushNamedAndRemoveUntil(context, Routes.main, (_) => false);
          }),
        ]),
      );
    }
    final ex = current;
    final info = exerciseByName(ex.name);
    final last = index == session.items.length - 1;
    // 체크와 무게까지 지워지니 되돌릴 수 있게 한다 (디자인 리뷰 11/04 #2)
    void deleteSet() {
      final number = ex.sets.length;
      final removed = ex.sets.last;
      setState(() => ex.sets.removeLast());
      // 빈 세트는 줄이 사라지는 것으로 충분하다. 체크한 기록이 지워질 때만 되돌릴 길을 준다
      if (!removed.done) return;
      toast(context, '$number세트를 지웠어요', actionLabel: '되돌리기', onAction: () {
        if (mounted) setState(() => ex.sets.add(removed));
      });
    }

    // 자주 쓰는 '추가'는 넓게, 되돌릴 수 있는 '삭제'는 회색 테두리로 (결정 dd1107-setdelete)
    final addButton = AppButton('+ 세트 추가', kind: ButtonKind.soft, onPressed: () => setState(() {
      final prev = ex.sets.last;
      ex.sets.add(SetEntry(kg: prev.kg, reps: prev.reps));
    }));
    final deleteButton = AppButton('세트 삭제', kind: ButtonKind.quiet, onPressed: ex.sets.length <= 1 ? null : deleteSet);
    // 아주 큰 글씨에서는 세트 줄처럼 위아래로 쌓아 높이가 어긋나지 않게 (디자인 리뷰 11/10 #1)
    final stackButtons = isLargeText(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          // 글씨 크기를 따라 아이콘도 커지게 (디자인 리뷰 11/30 #2)
          Icon(Icons.timer_outlined, size: scaledIcon(context, 20, max: 32), color: AppColors.primaryDark),
          const SizedBox(width: AppSpace.s),
          Flexible(child: Text(elapsed, softWrap: false)),
        ]),
        // 같은 창을 여는 버튼이 두 개라 헷갈려서 하나로 (디자인 리뷰 10/30 #7)
        // 왼쪽 타이머와 위계를 맞춰 본문 굵은 글씨 크기로. 색은 글자 버튼 색 그대로 (디자인 리뷰 12/03 #3)
        actions: [
          TextButton(
            onPressed: _showList,
            style: TextButton.styleFrom(textStyle: AppText.bodyStrong, padding: const EdgeInsets.symmetric(horizontal: AppSpace.page)),
            child: const Text('목록·순서'),
          ),
        ],
      ),
      // 옆으로 밀거나 위 막대를 눌러 종목을 옮긴다
      body: Column(children: [
      SessionProgress(session: session, index: index, onTap: (i) => setState(() => index = i)),
      Expanded(child: DaySwipe(day: index, count: session.items.length, onChanged: (i) => setState(() => index = i),
      child: SlideOnChange(value: index, child: TabBody(
        // 종목이 바뀌면 이름과 경고가 보이게 맨 위에서 시작한다 (리뷰 12/31 #1)
        key: ObjectKey(ex), top: AppSpace.xs, children: [
        // 끝까지 하고 나서야 저장 안 된다는 걸 알지 않게 처음부터 알린다 (리뷰 10/28 #6)
        if (demo.isGuest) const GuestBanner('체크해 볼 수 있지만 저장되지 않아요.'),
        // 세트 칸이 위로 오게 그림을 작게 이름 옆에 (결정 dd1104-session-layout). 자세히는 '운동 방법'에서
        Row(children: [
          if (info != null) ...[
            ExerciseFigureView(info.id, size: 64, radius: AppRadius.medium),
            const SizedBox(width: AppSpace.m),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              WordText(ex.name, style: AppText.h1),
            ]),
          ),
        ]),
        // 아픈 부위와 겹치면 운동 상세와 같은 경고 상자를 그림 바로 아래에 (리뷰 10/28 #3)
        if (info != null && info.avoidFor.any(demo.painAreas.contains))
          WarningBox(painPhrase(info.avoidFor.where(demo.painAreas.contains).toList())),
        if (info != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.m),
            child: AppCard(child: WordText(info.caution)),
          ),
        Wrap(spacing: AppSpace.s, runSpacing: AppSpace.s, children: [
          ActionChip(
            avatar: Icon(Icons.menu_book_outlined, size: scaledIcon(context, 18, max: 32)),
            label: const Text('운동 방법'),
            onPressed: () => Navigator.pushNamed(context, Routes.exerciseDetail, arguments: ex.name),
          ),
          ActionChip(avatar: Icon(Icons.swap_horiz, size: scaledIcon(context, 18, max: 32)), label: const Text('운동 대체'), onPressed: _swap),
        ]),
        const SizedBox(height: AppSpace.m),
        // 세트 칸이 화면 위쪽에 오도록 그림을 줄이고, 무게 고르는 법은 쉬운 말과 본문 글씨로 (리뷰 10/28 #7)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s),
          child: WordText('목표 ${ex.target}${ex.bodyweight ? '' : '\n무게: 마지막에 ${_rule.repsInReserve} 더 할 수 있을 만큼'}',
              style: AppText.body),
        ),
        if (ex.hasSuggestedKg) const Muted('회색은 지난번 무게예요.'),
        for (var i = 0; i < ex.sets.length; i++)
          SetRow(
            key: ValueKey('${ex.name}-$i'),
            number: i + 1,
            entry: ex.sets[i],
            unit: ex.unit,
            bodyweight: ex.bodyweight,
            problem: identical(_wrong, ex.sets[i]) ? ex.problemOf(ex.sets[i]) : null,
            onReps: (v) => setState(() => ex.sets[i].reps = v),
            onLeave: () => _checkEdited(ex.sets[i]),
            onToggle: () => _toggleSet(i),
            onKg: (v) => setState(() => ex.copyKgDown(i, v)),
            keepKg: () {
              final undo = ex.keepKg();
              return () => setState(undo);
            },
          ),
        if (stackButtons) ...[addButton, deleteButton]
        else
          ButtonPair(left: deleteButton, right: addButton, rightFlex: 2),
      ])))),
      ]),
      bottomNavigationBar: BottomActionBar(
          child: ButtonPair(
            left: index > 0 ? AppButton('이전', kind: ButtonKind.soft, top: 0, onPressed: () => setState(() => index--)) : null,
            // 남은 세트가 있으면 연하게, 다 하면 진하게 바뀌어 넘어갈 때를 알린다
            right: AppButton(last ? '운동 완료' : '다음 운동', top: 0,
                kind: last || ex.sets.every((s) => s.done) ? ButtonKind.primary : ButtonKind.soft, onPressed: last ? _finish : () => setState(() => index++)),
            rightFlex: 2,
          ),
      ),
    );
  }
}
