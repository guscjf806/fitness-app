/// 개인운동 루틴 짜기와 수업루틴 짜기가 같이 쓰는 부품 (디자인 리뷰 12/30 #7)
library;

import 'package:flutter/material.dart';

import '../../logic/pt_routine.dart';
import '../../services/pt_writer_service.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// 회원을 고르고 여러 명 것을 AI로 짜는 화면의 공통 동작
mixin MemberWriter<T extends StatefulWidget> on State<T> {
  final Set<String> picked = {};
  final Set<String> working = {};

  /// 고른 회원. 목록 순서대로
  List<String> get names => [for (final m in demo.activeMembers) if (picked.contains(m)) m];

  @override
  void initState() {
    super.initState();
    if (demo.activeMembers.length == 1) picked.add(demo.activeMembers.first);
  }

  /// [names]마다 [one]을 하고 결과를 토스트로 알린다. [undo]가 있으면 되돌리기도 붙인다
  Future<void> writeEach(List<String> names, Future<void> Function(String m) one, {required String Function(int made) done, VoidCallback? undo}) async {
    final failed = <String>{};
    var made = 0;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => working.addAll(names));
    Future<void> run(String m) async {
      try {
        await one(m);
        made++;
      } on PtWriterException catch (e) {
        failed.add(e.message);
      } catch (_) {
        failed.add('AI의 답을 읽지 못했어요. 다시 눌러 주세요');
      } finally {
        if (mounted) setState(() => working.remove(m));
      }
    }

    // 한꺼번에 너무 많이 부르지 않게 세 명씩
    for (var i = 0; i < names.length; i += 3) {
      await Future.wait([for (final m in names.skip(i).take(3)) run(m)]);
    }
    if (!mounted) return;
    if (failed.isNotEmpty) {
      toast(context, made == 0 ? failed.first : '$made명만 짰어요. ${failed.first}');
      return;
    }
    toast(context, done(made), actionLabel: undo == null ? null : '되돌리기', onAction: undo);
  }

  /// 짠 뒤에 설정을 바꿨으면([note]) 그대로 쓸지 한 번 묻는다 (리뷰 12/30 #1)
  Future<bool> keepChanged(String note, String action) async =>
      note.isEmpty || await confirmDialog(context, title: '바꾸기 전 설정으로 짠 루틴이에요', body: '$note.', keepLabel: '다시 볼게요', okLabel: '그래도 $action');

  /// 누구 것을 짤지 고르는 칩
  List<Widget> memberChips(String label) => [
        FieldLabel(label, sub: '여러 명을 한 번에 골라도 돼요'),
        ChipWrap([
          for (final m in demo.activeMembers)
            SelectChip(m, selected: picked.contains(m), onSelected: (v) => setState(() => v ? picked.add(m) : picked.remove(m))),
        ]),
        if (demo.activeMembers.isEmpty) const Muted('연결된 회원이 없어요.'),
        const SizedBox(height: AppSpace.m),
      ];

  /// 맨 아래 짜기 버튼. 다 짰으면 보내기·복사와 헷갈려 잘못 누르지 않게 연한 버튼으로 (디자인 리뷰 12/30 #1)
  List<Widget> writeButton(String kind, {required bool Function(String m) made, required ValueChanged<List<String>> onPressed}) {
    final names = this.names;
    if (names.isEmpty) return const [];
    final again = names.every(made);
    final verb = again ? '다시 짜기' : '짜기';
    return [
      AppButton(
          working.isNotEmpty
              ? 'AI가 짜고 있어요'
              : names.length == 1
                  ? '${names.first} 회원님 $kind $verb'
                  : '고른 ${names.length}명 $kind $verb',
          top: 0,
          kind: again ? ButtonKind.soft : ButtonKind.primary,
          onPressed: working.isNotEmpty ? null : () => onPressed(names)),
      const Muted('회원 이름, 무게, 불편한 부위는 AI에게 보내지 않아요.', top: AppSpace.s),
    ];
  }
}

/// 짠 뒤에 설정이 바뀌었다는 안내 (리뷰 12/30 #1)
class ChangedNote extends StatelessWidget {
  const ChangedNote(this.note, {super.key});
  final String note;

  @override
  Widget build(BuildContext context) => note.isEmpty
      ? const SizedBox.shrink()
      : Padding(padding: const EdgeInsets.only(bottom: AppSpace.s), child: WarningBox(note, top: 0, caution: true, detail: '아래는 바꾸기 전 설정으로 짠 루틴이에요'));
}

class WritingRow extends StatelessWidget {
  const WritingRow(this.kind, {super.key});
  final String kind;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.m),
        child: Row(children: [const InlineSpinner(), const SizedBox(width: AppSpace.s), Expanded(child: Muted('$kind을 짜고 있어요. 1분쯤 걸릴 수 있어요', bottom: 0))]),
      );
}

/// '목적 · 불편한 부위 · 그 밖' 접는 칸. 목적과 불편한 부위는 두 화면이 같은 값을 쓴다
class RoutinePrefsFold extends StatelessWidget {
  const RoutinePrefsFold({super.key, required this.prefs, this.intro, required this.painSub, required this.note, required this.noteKey, required this.noteHint, required this.onNote});
  final RoutinePrefs prefs;
  final String? intro;
  final String painSub;
  final String note;
  final Key noteKey;
  final String noteHint;
  final ValueChanged<String> onNote;

  @override
  Widget build(BuildContext context) => FoldTile(
        title: const WordText('목적 · 불편한 부위 · 그 밖'),
        subtitle: Muted([prefs.goal, if (prefs.pains.isNotEmpty) '${prefs.pains.join('·')} 불편', if (note.trim().isNotEmpty) '따로 정한 방식 있음'].join(' · '), bottom: 0),
        children: [
          if (intro != null) Muted(intro!),
          const FieldLabel('운동 목적'),
          Seg(options: routineGoals, value: prefs.goal, onChanged: (v) => demo.update(() => prefs.goal = v)),
          FieldLabel('불편한 부위', sub: painSub),
          ChipWrap([
            for (final p in routinePains)
              SelectChip(p, selected: prefs.pains.contains(p), onSelected: (v) => demo.update(() => v ? prefs.pains.add(p) : prefs.pains.remove(p))),
          ]),
          const SizedBox(height: AppSpace.m),
          TextFormField(
            key: noteKey,
            initialValue: note,
            minLines: 2,
            maxLines: null,
            maxLength: 300,
            decoration: InputDecoration(
                labelText: '따로 정한 방식 (선택)',
                hintText: noteHint,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                alignLabelWithHint: true,
                helperText: 'AI에게 보내요. 이름이나 건강 이야기는 적지 마세요',
                helperMaxLines: 2),
            onChanged: (v) => demo.update(() => onNote(v)),
          ),
        ],
      );
}

/// 루틴의 운동 한 줄: 그림, 이름, 그 아래 [lines]
class RoutineRow extends StatelessWidget {
  const RoutineRow(this.exercise, {super.key, this.label, required this.lines, this.onTap});
  final String exercise;

  /// 이름 대신 보일 글. '레그 컬 (신규)'
  final String? label;
  final List<String> lines;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => LineRow(
        onTap: onTap,
        showArrow: onTap != null,
        left: Row(children: [
          ExerciseThumb(exercise),
          const SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              WordText(label ?? exercise),
              for (final l in lines) Muted(l, bottom: 0),
            ]),
          ),
        ]),
      );
}
