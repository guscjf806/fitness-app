import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../logic/log_memo.dart';
import '../../logic/pt_class.dart';
import '../../logic/pt_routine.dart';
import '../../routes.dart';
import '../../services/pt_writer_service.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'routine_shared.dart';

/// S27 수업루틴 짜기. 선생님만 보고, 회원에게 보내지 않는다 (사용자 요청 2026-12-29)
class ClassWriteScreen extends StatefulWidget {
  const ClassWriteScreen({super.key});

  @override
  State<ClassWriteScreen> createState() => _ClassWriteScreenState();
}

class _ClassWriteScreenState extends State<ClassWriteScreen> with MemberWriter {
  DateTime _dateOf(String m) => demo.classPrefsOf(m).date ?? demo.nextClassOf(m) ?? todayDate;

  ClassInput _input(String m) {
    final date = _dateOf(m);
    return ClassInput.of(
        member: m, logs: demo.logsOf(m), prefs: demo.routinePrefsOf(m), mine: demo.classPrefsOf(m), date: date,
        weekly: demo.routineOfWeek(m, DateTime(date.year, date.month, date.day - date.weekday + 1)));
  }

  void _put(String m, ClassRoutine? r) => demo.update(() => r == null ? demo.classRoutines.remove(m) : demo.classRoutines[m] = r);

  Future<void> _make(List<String> names) async {
    final before = {for (final m in names) m: demo.classRoutines[m]};
    final jobs = {for (final m in names) m: _input(m)};
    await writeEach(names, (m) async => _put(m, jobs[m]!.build(await writeClassRoutine(jobs[m]!.request))),
        done: (n) => '$n명의 수업루틴을 짰어요', undo: before.values.any((r) => r != null) ? () => before.forEach(_put) : null);
  }

  Future<void> _copy(String m, ClassRoutine r) async {
    if (!await keepChanged(changedNote(r.basis, _input(m).basis), '복사하기')) return;
    await Clipboard.setData(ClipboardData(text: classText(m, r)));
    if (mounted) toast(context, '$m 회원님 수업루틴을 복사했어요');
  }

  Future<void> _pickDate(String m) async {
    final date = _dateOf(m);
    final t = todayDate;
    final day = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: date.isBefore(t) ? date : t,
      lastDate: DateTime(t.year, t.month, t.day + 60),
      helpText: '수업 날짜',
    );
    if (day != null) demo.update(() => demo.classPrefsOf(m).date = day);
  }

  /// 종목 하나를 고치거나([at]) 더한다(null)
  void _edit(String m, ClassRoutine r, int? at) => showAppSheet<void>(
        context,
        builder: (sheet) => _ClassItemSheet(
          input: _input(m),
          item: at == null ? null : r.items[at],
          onDone: (item) {
            Navigator.pop(sheet);
            _put(m, at == null ? (item == null ? r : r.add(item)) : r.replace(at, item));
            if (item == null) toast(context, '운동을 뺐어요', actionLabel: '되돌리기', onAction: () => _put(m, r));
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AppPage(title: '수업루틴 짜기', children: [
      const Muted('수업에서 할 운동을 최대 무게와 최대 개수로 짜요. 선생님만 보고, 회원님께는 보이지 않아요.'),
      ...memberChips('누구 수업을 짤까요?'),
      for (final m in names) _memberCard(m),
      ...writeButton('수업루틴', made: (m) => demo.classRoutines[m] != null, onPressed: _make),
    ]);
  }

  Widget _memberCard(String m) {
    final input = _input(m);
    final prefs = demo.routinePrefsOf(m);
    final mine = demo.classPrefsOf(m);
    final logs = demo.logsOf(m).length;
    final booked = mine.date == null && demo.nextClassOf(m) != null;
    final result = demo.classRoutines[m];
    void change(VoidCallback f) => demo.update(f);
    return AppCard(
      key: ValueKey('class-$m'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        WordText('$m 회원님', style: AppText.title),
        Muted('배운 운동 ${input.learned.length}개 · 앱에 있는 일지 $logs개', bottom: AppSpace.m),
        // 짜는 동안 바꾸면 결과와 설정이 어긋난다
        LockedWhile(
          working.contains(m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PickerField(
              label: '수업 날짜',
              icon: Icon(Icons.calendar_today_outlined, size: scaledIcon(context, 20, max: 32), color: AppColors.textSub),
              onTap: () => _pickDate(m),
              child: WordText('${logDateLabel(input.date)} (${dayLabels[input.date.weekday - 1]})${booked ? ' · 다음 예약' : input.date == todayDate ? ' · 오늘' : ''}'),
            ),
            const SizedBox(height: AppSpace.m),
            NumField(
              key: ValueKey('count-$m'),
              label: '지금까지 받은 수업 횟수',
              hint: '예: 15',
              value: '${mine.before + logs}',
              decimal: false,
              suffix: '회',
              onChanged: (v) => change(() {
                final n = (int.tryParse(v) ?? 0).clamp(0, 9000);
                // 앞으로 일지를 쓰면 횟수도 따라 늘게, 앱에 없는 예전 수업만 적어 둔다
                mine.before = n > logs ? n - logs : 0;
              }),
            ),
            Muted('${mine.rehab ? '' : '이번이 ${input.nth}회째예요. '}${input.stage.label}', top: AppSpace.xs),
            SwitchRow(title: '재활운동 회원', subtitle: '횟수 단계를 따르지 않아요', value: mine.rehab, onChanged: (v) => change(() => mine.rehab = v)),
            SwitchRow(
                title: '슈퍼세트 · 트라이세트로 묶기',
                subtitle: '안 배운 조합도 넣어요. 끄면 11회째부터 배운 조합만 넣어요',
                value: mine.tie,
                onChanged: (v) => change(() => mine.tie = v)),
            FieldLabel('수업 부위', sub: input.autoPart && input.partName != classParts.keys.first ? '3분할 순서로 골라 뒀어요. 바꿔도 돼요' : null),
            ChipWrap([
              for (final p in classParts.keys) SelectChip(p, selected: input.partName == p, onSelected: (_) => change(() => mine.part = p)),
            ]),
            RoutinePrefsFold(
                prefs: prefs, intro: '목적과 불편한 부위는 개인운동 루틴과 같이 써요', painSub: '부담이 가는 운동을 빼요',
                note: mine.note, noteKey: ValueKey('class-note-$m'), noteHint: '예: 하체를 두 가지 꼭 넣기', onNote: (v) => mine.note = v),
          ]),
        ),
        if (working.contains(m))
          const WritingRow('수업루틴')
        else if (result != null)
          _result(m, result),
      ]),
    );
  }

  Widget _result(String m, ClassRoutine r) {
    final changed = changedNote(r.basis, _input(m).basis);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H2('${r.date.month}/${r.date.day} (${dayLabels[r.date.weekday - 1]}) 수업루틴'),
        ChangedNote(changed),
        const Muted('운동을 누르면 바꾸거나 뺄 수 있어요'),
        for (final (at, size) in groupsOf(r.items.length, (i) => r.items[i].linked))
          if (size > 1)
            SuperSetGroup(superSetLabel(size), inCard: true, children: [for (var i = at; i < at + size; i++) _row(m, r, i)])
          else
            _row(m, r, at),
        Align(alignment: Alignment.centerRight, child: EndTextButton('+ 운동 추가', onPressed: () => _edit(m, r, null))),
        if (r.checks.isNotEmpty) WarningBox('확인해 주세요', caution: true, details: r.checks),
        if (r.reason.isNotEmpty) ...[const H2('이렇게 짠 이유'), WordText(r.reason)],
        AppButton('글로 복사', kind: ButtonKind.soft, onPressed: () => _copy(m, r)),
      ]);
  }

  Widget _row(String m, ClassRoutine r, int i) {
    final x = r.items[i];
    return RoutineRow(x.name,
        label: x.isNew ? '${x.name} (신규)' : null, lines: [if (x.dose.isNotEmpty) x.dose, if (x.push) '오늘 최고 기록 올리기'], onTap: () => _edit(m, r, i));
  }
}

/// 종목 바꾸기·기록 고치기·빼기. 앱에 없는 종목은 이름을 직접 적는다
class _ClassItemSheet extends StatefulWidget {
  const _ClassItemSheet({required this.input, required this.item, required this.onDone});
  final ClassInput input;

  /// 고칠 종목. 새로 더하면 null
  final ClassItem? item;

  /// 뺐으면 null
  final ValueChanged<ClassItem?> onDone;

  @override
  State<_ClassItemSheet> createState() => _ClassItemSheetState();
}

class _ClassItemSheetState extends State<_ClassItemSheet> {
  late final name = TextEditingController(text: widget.item?.name ?? '');
  late final dose = TextEditingController(text: widget.item?.dose ?? '');
  String? nameError, doseError;

  @override
  void dispose() {
    name.dispose();
    dose.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final got = await Navigator.pushNamed(context, Routes.exercisePick, arguments: 1);
    if (!mounted || got is! List<String> || got.isEmpty) return;
    setState(() {
      name.text = got.first;
      // 배운 운동이면 최고 기록을 채운다
      dose.text = widget.input.itemOf(got.first).dose;
      nameError = doseError = null;
    });
  }

  void _save() {
    final n = name.text.trim();
    if (n.isEmpty) {
      setState(() => nameError = '운동 이름을 적어 주세요');
      return;
    }
    final sets = parseDose(dose.text);
    if (sets.length > 1 || sets.any((s) => (s.reps ?? 0) <= 0)) {
      setState(() => doseError = "'40키로 20개'처럼 하나만 적어 주세요");
      return;
    }
    final s = sets.firstOrNull;
    final same = n == widget.item?.name;
    final made = widget.input.itemOf(n, best: s == null ? null : LogSet(kg: s.kg, reps: s.reps!, seconds: s.seconds, bar: s.bar, perSide: s.perSide && s.kg.isNotEmpty, note: s.note));
    // 적는 칸을 비웠으면 기록을 몰래 다시 채우지 않는다
    widget.onDone(ClassItem(made.name, best: s == null ? null : made.best, isNew: made.isNew, push: same && widget.item!.push));
  }

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SheetTitle(widget.item == null ? '운동 추가' : '운동 고치기'),
        const SizedBox(height: AppSpace.s),
        TextField(
          controller: name,
          decoration: InputDecoration(floatingLabelBehavior: FloatingLabelBehavior.always, labelText: '운동 이름', hintText: '예: 티바 로우', errorText: nameError),
          onChanged: (_) => setState(() => nameError = null),
        ),
        Align(alignment: Alignment.centerRight, child: EndTextButton('목록에서 고르기', onPressed: _pick)),
        TextField(
          controller: dose,
          decoration: InputDecoration(floatingLabelBehavior: FloatingLabelBehavior.always, labelText: '최대 무게 · 최대 개수 (선택)', hintText: '40키로 20개', errorText: doseError, errorMaxLines: 2),
          onChanged: (_) => setState(() => doseError = null),
        ),
        AppButton(widget.item == null ? '넣기' : '바꾸기', onPressed: _save),
        if (widget.item != null) Center(child: DangerTextButton('이 운동 빼기', onPressed: () => widget.onDone(null))),
      ]);
}

/// 선생님 홈과 회원·일지에서 수업루틴 짜기로 가는 카드
class ClassEntryCard extends StatelessWidget {
  const ClassEntryCard({super.key});

  @override
  Widget build(BuildContext context) => AppCard(
        showArrow: true,
        onTap: () => Navigator.pushNamed(context, Routes.classWrite),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          WordText('수업루틴 짜기', style: AppText.bodyStrong),
          Muted('다음 수업에서 할 운동을 짜요. 선생님만 봐요', bottom: 0),
        ]),
      );
}
