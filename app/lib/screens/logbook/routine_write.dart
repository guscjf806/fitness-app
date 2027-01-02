import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../logic/log_memo.dart';
import '../../logic/pt_routine.dart';
import '../../services/pt_writer_service.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'routine_days.dart';
import 'routine_shared.dart';

/// S26 개인운동 루틴 짜기 (선생님). 여러 회원을 한 번에 고를 수 있다 (사용자 요청 2026-12-29)
class RoutineWriteScreen extends StatefulWidget {
  const RoutineWriteScreen({super.key});

  @override
  State<RoutineWriteScreen> createState() => _RoutineWriteScreenState();
}

class _RoutineWriteScreenState extends State<RoutineWriteScreen> with MemberWriter {
  /// 토·일요일에는 보통 다음 주 것을 짠다
  bool next = todayDate.weekday >= DateTime.saturday;

  DateTime get week => routineWeek(next: next);

  late final notice = TextEditingController(text: demo.routineNotice);

  @override
  void dispose() {
    notice.dispose();
    super.dispose();
  }

  void _clearNotice() {
    final (old, at) = (demo.routineNotice, demo.routineNoticeWeek);
    void put(String text, DateTime? week) {
      if (mounted) notice.text = text;
      demo.update(() => demo
        ..routineNotice = text
        ..routineNoticeWeek = week);
    }

    put('', null);
    toast(context, '공지를 지웠어요', actionLabel: '되돌리기', onAction: () => put(old, at));
  }

  RoutineInput _input(String m) {
    final prefs = demo.routinePrefsOf(m);
    final (:days, :undecided) = prefs.classDaysOf(week, demo.bookedWeekdays(m, week));
    return RoutineInput.of(
        member: m, logs: demo.logsOf(m), prefs: prefs, week: week, classDays: days, undecided: undecided, last: demo.lastRoutineBefore(m, week));
  }

  void _put(String m, DateTime at, PtRoutine? r) => demo.update(() {
        final mine = demo.routineDrafts[m] ??= {};
        r == null ? mine.remove(at) : mine[at] = r;
      });

  Future<void> _make(List<String> names) async {
    final at = week;
    final before = {for (final m in names) m: demo.routineDrafts[m]?[at]};
    final jobs = {for (final m in names) m: _input(m)};
    final blocked = jobs.entries.where((e) => e.value.blocked != null).firstOrNull;
    if (blocked != null) {
      toast(context, '${blocked.key} 회원님: ${blocked.value.blocked}');
      return;
    }
    await writeEach(names, (m) async => _put(m, at, jobs[m]!.build(await writeRoutine(jobs[m]!.request), notice: demo.routineNotice)),
        done: (n) => '$n명의 루틴을 짰어요. 읽어 보고 보내 주세요', undo: before.values.any((r) => r != null) ? () => before.forEach((m, r) => _put(m, at, r)) : null);
  }

  Future<void> _copy(String m, PtRoutine r) async {
    if (!await keepChanged(changedNote(r.basis, _input(m).basis), '복사하기')) return;
    await Clipboard.setData(ClipboardData(text: kakaoRoutineText(m, r)));
    if (mounted) toast(context, '$m 회원님 루틴을 복사했어요. 카톡에 붙여 넣으세요');
  }

  Future<void> _send(String m, PtRoutine r) async {
    if (!await keepChanged(changedNote(r.basis, _input(m).basis), '보내기') || !mounted) return;
    demo.update(() => (demo.sentRoutines[m] ??= {})[r.week] = r);
    toast(context, demo.sendsStayHere ? savedHereNote : '$m 회원님께 개인운동 루틴을 보냈어요');
  }

  /// 이미 짠 루틴의 공지만 바꾼다. AI를 다시 부르지 않아 고친 운동은 그대로다 (리뷰 12/30 #4)
  void _changeNotice(Map<String, PtRoutine> old) {
    final notice = demo.routineNotice.trim();
    demo.update(() => old.forEach((m, r) => demo.routineDrafts[m]![r.week] = r.copyWith(notice: notice)));
    toast(context, notice.isEmpty ? '짠 루틴에서 공지를 뺐어요' : '짠 루틴의 공지를 바꿨어요',
        actionLabel: '되돌리기', onAction: () => old.forEach((m, r) => _put(m, r.week, r)));
  }

  /// 종목 하나를 고치거나([at]) 더한다(null)
  void _edit(String m, PtRoutine r, int day, int? at) {
    final d = r.days[day];
    showAppSheet<void>(
      context,
      builder: (sheet) => _ItemSheet(
        title: d.title,
        learned: _input(m).usable,
        item: at == null ? null : d.items[at],
        taken: {for (final x in d.items) x.name},
        linked: at != null && groupsOf(d.items.length, (i) => d.items[i].linked).any((g) => g.$2 > 1 && at >= g.$1 && at < g.$1 + g.$2),
        onDone: (item) {
          Navigator.pop(sheet);
          final changed = at == null ? (item == null ? d : d.add(item)) : d.replace(at, item);
          _put(m, r.week, r.copyWith(days: [for (final (i, x) in r.days.indexed) i == day ? changed : x]));
          if (item == null) toast(context, '운동을 뺐어요', actionLabel: '되돌리기', onAction: () => _put(m, r.week, r));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sat = DateTime(week.year, week.month, week.day + 5);
    // 짠 뒤에 공지를 고친 회원
    final oldNotice = {
      for (final m in names)
        if (!working.contains(m)) m: ?demo.routineDrafts[m]?[week],
    }..removeWhere((_, r) => r.notice == demo.routineNotice.trim());
    return AppPage(title: '개인운동 루틴 짜기', children: [
      const Muted('회원을 고르면 수업에서 배운 운동과 최고 기록으로 일주일 루틴을 짜요. 보내기 전에는 회원님께 보이지 않아요.'),
      LockedWhile(working.isNotEmpty, child: Seg(options: const ['이번 주', '다음 주'], value: next ? '다음 주' : '이번 주', onChanged: (v) => setState(() => next = v == '다음 주'))),
      Muted('${week.month}월 ${week.day}일(월) ~ ${sat.month}월 ${sat.day}일(토) · 일요일은 쉬어요'),
      ...memberChips('누구 루틴을 짤까요?'),
      TextFormField(
        controller: notice,
        minLines: 2,
        maxLines: null,
        keyboardType: TextInputType.multiline,
        decoration: const InputDecoration(
            labelText: '공지 멘트 (선택)',
            hintText: '예: 금요일, 토요일은 11시부터 6시까지 운영합니다~!',
            hintMaxLines: 3,
            floatingLabelBehavior: FloatingLabelBehavior.always,
            alignLabelWithHint: true),
        onChanged: (v) => demo.update(() => demo
          ..routineNotice = v
          ..routineNoticeWeek = week),
      ),
      if (demo.routineNotice.trim().isNotEmpty && demo.routineNoticeWeek != week)
        LineRow(
            left: const TitleNote('지난번에 적은 공지예요', '이 주에도 맞는지 봐 주세요. 그대로 두면 새로 짜는 루틴에 붙어요', strong: true),
            hasControl: true,
            right: EndTextButton('지우기', semanticsLabel: '공지 지우기', onPressed: _clearNotice))
      else
        const Muted('새로 짜는 루틴의 맨 끝에 적은 그대로 붙어요', top: AppSpace.xs, bottom: 0),
      const SizedBox(height: AppSpace.m),
      if (oldNotice.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.m),
          child: AppButton(demo.routineNotice.trim().isEmpty ? '짠 루틴에서 공지 빼기' : '짠 루틴의 공지 바꾸기', kind: ButtonKind.soft, top: 0, onPressed: () => _changeNotice(oldNotice)),
        ),
      for (final m in names) _memberCard(m),
      ...writeButton('루틴', made: (m) => demo.routineDrafts[m]?[week] != null, onPressed: _make),
    ]);
  }

  Widget _memberCard(String m) {
    final input = _input(m);
    final prefs = input.prefs;
    final (:days, :undecided) = prefs.classDaysOf(week, demo.bookedWeekdays(m, week));
    final classDays = undecided ? const <int>{} : days;
    final combos = learnedCombos(demo.logsOf(m)).length;
    final draft = demo.routineDrafts[m]?[week];
    void change(VoidCallback f) => demo.update(f);
    return AppCard(
      key: ValueKey('routine-$m'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        WordText('$m 회원님', style: AppText.title),
        Muted(input.learned.isEmpty ? '배운 운동이 아직 없어요. 운동일지를 먼저 보내 주세요.' : '배운 운동 ${input.learned.length}개 · 묶어서 배운 조합 $combos개', bottom: AppSpace.m),
        // 짜는 동안 바꾸면 결과와 설정이 어긋난다
        LockedWhile(
          working.contains(m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const FieldLabel('수업 요일', sub: '수업 날에는 개인운동을 넣지 않아요'),
            ChipWrap([
              for (var w = 1; w <= 6; w++)
                SelectChip(dayLabels[w - 1], selected: classDays.contains(w), onSelected: (v) => change(
                    () => prefs.classDays[week] = (days: v ? {...classDays, w} : ({...classDays}..remove(w)), undecided: false))),
              SelectChip('아직 몰라요', selected: undecided, onSelected: (v) => change(() => prefs.classDays[week] = (days: days, undecided: v))),
            ]),
            Muted(
                input.days.isEmpty
                    ? '이 주에는 개인운동을 할 날이 없어요'
                    : '개인운동 할 날: ${[for (final d in input.days) dayLabels[d.weekday - 1]].join('·')}${undecided ? ' (${input.days.length}일)' : ''}',
                top: AppSpace.xs),
            SwitchRow(
                title: '3분할로 나누기',
                subtitle: '등+어깨 → 가슴+팔 → 하체+어깨',
                value: prefs.split,
                onChanged: (v) => change(() => prefs.split = v)),
            SwitchRow(
                title: '슈퍼세트 넣기',
                subtitle: combos == 0 ? '수업에서 묶어서 배운 조합이 아직 없어요' : '수업에서 배운 조합만 하루 1~2개',
                value: prefs.superset && combos > 0,
                onChanged: (v) => combos == 0 ? toast(context, '수업에서 묶어서 배운 조합이 아직 없어요') : change(() => prefs.superset = v)),
            RoutinePrefsFold(
                prefs: prefs, painSub: '부담이 가는 운동을 빼고, 끝에 주의 멘트를 붙여요',
                note: prefs.note, noteKey: ValueKey('note-$m'), noteHint: '예: 하체를 일주일에 두 번', onNote: (v) => prefs.note = v),
          ]),
        ),
        if (working.contains(m))
          const WritingRow('루틴')
        else if (draft != null)
          _result(m, draft),
      ]),
    );
  }

  Widget _result(String m, PtRoutine r) {
    final sent = demo.sentRoutines[m]?[r.week];
    final changed = changedNote(r.basis, _input(m).basis);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const H2('짠 루틴'),
      ChangedNote(changed),
      const Muted('운동을 누르면 바꾸거나 뺄 수 있어요'),
      for (final (i, d) in r.days.indexed) ...[
        RoutineDayView(d, onTap: (at) => _edit(m, r, i, at)),
        Align(alignment: Alignment.centerRight, child: EndTextButton('+ 운동 추가', onPressed: () => _edit(m, r, i, null))),
      ],
      if (r.caution.isNotEmpty) WordText(r.caution),
      if (r.notice.isNotEmpty) Padding(padding: const EdgeInsets.only(top: AppSpace.s), child: WordText(r.notice)),
      if (r.checks.isNotEmpty) WarningBox('확인해 주세요', caution: true, details: r.checks),
      if (r.reason.isNotEmpty) ...[
        const H2('이렇게 짠 이유'),
        const Muted('선생님만 봐요', bottom: AppSpace.xs),
        WordText(r.reason),
      ],
      if (sent != null) Muted(identical(sent, r) ? (demo.sendsStayHere ? '앱에 저장했어요. 아직 회원 폰으로는 가지 않아요' : '회원님께 보낸 루틴이에요') : '고친 내용은 아직 보내지 않았어요', top: AppSpace.m, bottom: 0),
      AppButton(sent == null ? '$m 회원님께 보내기' : '$m 회원님께 다시 보내기', onPressed: identical(sent, r) ? null : () => _send(m, r)),
      AppButton('카톡용으로 복사', kind: ButtonKind.soft, top: AppSpace.s, onPressed: () => _copy(m, r)),
    ]);
  }
}

/// 종목 바꾸기·기록 고치기·빼기
class _ItemSheet extends StatefulWidget {
  const _ItemSheet({required this.title, required this.learned, required this.item, required this.taken, required this.linked, required this.onDone});
  final String title;
  final List<Learned> learned;

  /// 고칠 종목. 새로 더하면 null
  final LogItem? item;
  final Set<String> taken;
  final bool linked;

  /// 뺐으면 null
  final ValueChanged<LogItem?> onDone;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late String? name = widget.item?.name;
  late final dose = TextEditingController(text: widget.item == null ? '' : _text(widget.item!));
  String? error;

  static String _text(LogItem x) => doseLines(x.records, kakao: true).join(', ');

  @override
  void dispose() {
    dose.dispose();
    super.dispose();
  }

  void _save() {
    if (name == null) {
      setState(() => error = '운동을 골라 주세요');
      return;
    }
    final sets = parseDose(dose.text);
    if (sets.isEmpty || sets.any((s) => (s.reps ?? 0) <= 0)) {
      setState(() => error = "'40키로 20개 4세트'처럼 적어 주세요");
      return;
    }
    widget.onDone(LogItem.of(name!, [for (final s in sets) s.toLogSet()]));
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SheetTitle(widget.item == null ? '운동 추가' : '운동 고치기'),
        Muted(widget.title, bottom: 0),
        const SizedBox(height: AppSpace.s),
        DropdownButtonFormField<String>(
          initialValue: name,
          isExpanded: true,
          decoration: const InputDecoration(labelText: '배운 운동'),
          items: [
            for (final n in {?widget.item?.name, for (final x in widget.learned) if (!widget.taken.contains(x.name)) x.name}) DropdownMenuItem(value: n, child: Text(n)),
          ],
          onChanged: (v) => setState(() {
            name = v;
            error = null;
            // 바꾼 운동의 최고 기록을 채운다
            final x = widget.learned.where((x) => x.name == v).firstOrNull;
            if (x != null) dose.text = _text(x.toItem());
          }),
        ),
        const SizedBox(height: AppSpace.m),
        TextField(
          controller: dose,
          decoration: InputDecoration(floatingLabelBehavior: FloatingLabelBehavior.always, labelText: '무게 · 개수 · 세트', hintText: '40키로 20개 4세트', errorText: error, errorMaxLines: 2),
          onChanged: (_) => setState(() => error = null),
        ),
        if (widget.linked) const Muted('묶은 운동을 바꾸거나 빼면 배운 조합이 아니게 돼서 묶음이 풀려요', top: AppSpace.s, bottom: 0),
        AppButton(widget.item == null ? '넣기' : '바꾸기', onPressed: _save),
        if (widget.item != null) Center(child: DangerTextButton('이 운동 빼기', onPressed: () => widget.onDone(null))),
      ]);
}
