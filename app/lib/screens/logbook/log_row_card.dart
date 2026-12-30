import 'package:flutter/material.dart';

import '../../data/mock_data.dart';
import '../../logic/log_ai.dart';
import '../../routes.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'log_write_model.dart';

/// 일지 작성의 종목 카드 한 장: 종목, 무게·횟수·세트, 영상 (디자인 리뷰 11/28 #3)
class LogRowCard extends StatelessWidget {
  const LogRowCard({
    super.key,
    required this.row,
    required this.index,
    required this.number,
    required this.showHeader,
    this.group = '',
    required this.onChanged,
    required this.onRemove,
    required this.onAddVideo,
    required this.onRemoveVideo,
  });
  final LogRow row;
  final int index;

  /// 화면에 보이는 번호. 묶은 종목은 '3-1' (디자인 리뷰 12/29 #2)
  final String number;

  /// 줄이 여러 개일 때만 '종목 N'과 [빼기]를 보인다
  final bool showHeader;

  /// 묶어서 한 종목이면 '슈퍼세트' 같은 이름
  final String group;

  /// 값을 바꾼 뒤 화면을 다시 그린다
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback onAddVideo;
  final ValueChanged<int> onRemoveVideo;

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final r = row;
    if (r.folded) return _folded(context);
    return AppCard(
      child: Column(children: [
        if (showHeader)
          Row(children: [
            Expanded(child: WordText('종목 $number${group.isEmpty ? '' : ' · $group'}', style: AppText.bodyStrong)),
            EndTextButton('빼기', danger: true, onPressed: onRemove),
          ]),
        // 카드 안은 좁아서 글자가 잘리지 않게 종목 칸과 '직접 입력'을 두 줄로
        r.custom
            ? TextFormField(
                initialValue: r.customName,
                decoration: const InputDecoration(labelText: '종목 이름', hintText: '예: TRX 로우'),
                onChanged: (v) => _set(() => r.customName = v),
              )
            : PickerField(
                label: '종목',
                icon: Icon(Icons.chevron_right, size: scaledIcon(context, 24, max: 40), color: AppColors.textSub),
                // 운동 추가하기(S21)에서 1개를 고른다
                onTap: () async {
                  final picked = await Navigator.pushNamed(context, Routes.exercisePick, arguments: 1);
                  if (picked is List<String> && picked.isNotEmpty) _set(() => r.exercise = picked.first);
                },
                child: Row(children: [
                  if (r.exercise != null) ...[
                    ExerciseThumb(r.exercise!, size: 32),
                    const SizedBox(width: AppSpace.m),
                  ],
                  Expanded(
                    child: WordText(r.exercise ?? '종목을 골라 주세요',
                        style: r.exercise == null ? const TextStyle(color: AppColors.textSub) : null),
                  ),
                ]),
              ),
        if (r.unsure) const Muted('묶은 종목의 세트를 짐작해서 나눴어요. 맞는지 봐 주세요', top: AppSpace.xs, bottom: 0),
        // 칩이 하나여도 오른쪽 끝에 붙게 폭을 다 쓴다
        SizedBox(
          width: double.infinity,
          child: Wrap(alignment: WrapAlignment.end, spacing: AppSpace.s, children: [
          if (index > 0) SelectChip('앞 종목과 묶기', selected: r.linked, onSelected: (v) => _set(() => r.linked = v)),
          SelectChip('직접 입력', selected: r.custom, onSelected: (v) => _set(() {
            // 고른 종목 이름을 미리 채워 영상 이름이 비지 않게 (리뷰 11/29 #3)
            if (v && r.customName.trim().isEmpty && r.exercise != null) r.customName = r.exercise!;
            r.custom = v;
          })),
          ]),
        ),
        const SizedBox(height: AppSpace.m),
        for (var i = 0; i < r.lines.length; i++) _line(context, r.lines[i], i),
        // 큰 글씨에서 안내가 좁은 칸에 꺾이지 않게 한 줄을 다 쓴다 (디자인 리뷰 12/29 #7)
        if (isLargeText(context)) ...[
          const SizedBox(width: double.infinity, child: Muted('맨몸이면 무게 칸을 비워 두세요', bottom: 0)),
          Align(alignment: Alignment.centerRight, child: _addLine()),
        ] else
          Row(children: [
            const Expanded(child: Muted('맨몸이면 무게 칸을 비워 두세요', bottom: 0)),
            _addLine(),
          ]),
        const SizedBox(height: AppSpace.s),
        TextFormField(
          initialValue: r.desc,
          minLines: 1,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(labelText: '자세 설명', hintText: '안 적어도 괜찮아요', floatingLabelBehavior: FloatingLabelBehavior.always),
          onChanged: (v) => _set(() {
            r.desc = v;
            r.aiWritten = false;
          }),
        ),
        for (var j = 0; j < r.videos.length; j++)
          LineRow(
            left: WordText(r.videoLabel(r.videos[j])),
            right: EndTextButton('빼기', danger: true, onPressed: () => onRemoveVideo(j)),
          ),
        SizedBox(
          width: double.infinity,
          child: Wrap(alignment: r.problem == null ? WrapAlignment.spaceBetween : WrapAlignment.end, children: [
            // 다 채운 종목은 다시 접어 화면을 짧게. 펼쳐 봤으니 '짐작해서 나눴어요'도 끈다 (디자인 리뷰 12/29 #4)
            if (r.problem == null)
              TextButton(
                onPressed: () => _set(() {
                  r.folded = true;
                  r.unsure = false;
                }),
                child: const Text('접기'),
              ),
            EndTextButton('영상 추가', icon: Icons.videocam_outlined, onPressed: onAddVideo),
          ]),
        ),
      ]),
    );
  }

  Widget _addLine() => EndTextButton(
        '+ 세트 줄 추가',
        // 앞 줄과 같은 무게로 시작해 달라진 숫자만 고친다
        onPressed: () => _set(() => row.lines.add(row.lines.last.copy()
          ..reps = ''
          ..sets = '1'
          ..note = '')),
      );

  /// 세트 한 줄: 무게·횟수·세트와 표시(한쪽·빈바·보조)
  Widget _line(BuildContext context, LogLine l, int i) {
    final r = row;
    // 휴대폰에서 숫자 자판이 뜨게 공용 숫자 칸으로 (디자인 리뷰 11/01 #2)
    final weight = NumField(
        key: ValueKey(('kg', l, l.bar)), label: l.bar ? '빈 바' : '무게', suffix: l.bar ? null : 'kg', hint: '60', enabled: !l.bar, value: l.bar ? '' : l.kg, onChanged: (v) => _set(() => l.kg = v));
    final reps = NumField(
        key: ValueKey(('reps', l, r.isHold)), label: r.isHold ? '시간(초)' : '횟수', hint: r.isHold ? '30' : '8', decimal: false, value: l.reps, onChanged: (v) => _set(() => l.reps = v));
    final sets = NumField(key: ValueKey(('sets', l)), label: '세트', hint: '4', decimal: false, value: l.sets, onChanged: (v) => _set(() => l.sets = v));
    return Column(children: [
      // 아주 큰 글씨에서는 무게 칸이 잘리지 않게 한 줄을 다 쓰고, 횟수·세트는 아래 줄로 (디자인 리뷰 11/29 #1)
      if (isLargeText(context)) ...[
        weight,
        const SizedBox(height: AppSpace.m),
        Row(children: [Expanded(child: reps), const SizedBox(width: AppSpace.s), Expanded(child: sets)]),
      ] else
        Row(children: [
          Expanded(child: weight),
          const SizedBox(width: AppSpace.s),
          Expanded(child: reps),
          const SizedBox(width: AppSpace.s),
          Expanded(child: sets),
        ]),
      Row(children: [
        Expanded(
          child: Wrap(spacing: AppSpace.s, children: [
            SelectChip('한쪽', selected: l.perSide, onSelected: (v) => _set(() {
              l.perSide = v;
              if (v) l.bar = false;
            })),
            SelectChip('빈바', selected: l.bar, onSelected: (v) => _set(() {
              l.bar = v;
              if (v) l.perSide = false;
            })),
            SelectChip('보조', selected: l.note == '보조', onSelected: (v) => _set(() => l.note = v ? '보조' : '')),
            // 메모에 적은 다른 말('천천히' 등)도 남기고, 누르면 뺀다
            if (l.note.isNotEmpty && l.note != '보조') SelectChip(l.note, selected: true, onSelected: (_) => _set(() => l.note = '')),
          ]),
        ),
        if (r.lines.length > 1)
          IconButton(
            tooltip: '${i + 1}번째 세트 줄 빼기',
            icon: Icon(Icons.close, size: scaledIcon(context, 20, max: 32), color: AppColors.textSub),
            onPressed: () => _set(() => r.lines.remove(l)),
          ),
      ]),
      const SizedBox(height: AppSpace.m),
    ]);
  }

  /// 메모에서 정리한 종목: 짧게 보여 주고 누르면 펼친다
  Widget _folded(BuildContext context) {
    final r = row;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (group.isNotEmpty) Muted(group, bottom: AppSpace.xs),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExerciseThumb(r.name),
          const SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              WordText('$number. ${r.name}', style: AppText.bodyStrong),
              for (final line in doseLines([for (final l in r.lines) l.toLogSet(r.isHold)])) WordText(line),
              if (!r.aiWritten && r.desc.trim().isNotEmpty)
                Muted(r.desc.replaceAll(RegExp(r'\s+'), ' '), top: AppSpace.xs, bottom: 0, maxLines: 2),
              if (r.unsure) const Muted('묶은 종목의 세트를 짐작해서 나눴어요. 맞는지 봐 주세요', top: AppSpace.xs, bottom: 0),
              if (r.videos.isNotEmpty) Muted('영상 ${r.videos.length}개', top: AppSpace.xs, bottom: 0),
            ]),
          ),
          EndTextButton('고치기', onPressed: () => _set(() => r.folded = false)),
        ]),
        // 회원에게 가는 글이라 보내기 전에 다 읽을 수 있게 줄이지 않고, 길어서 카드 폭을 다 쓴다
        if (r.aiWritten) ...[
          const SizedBox(height: AppSpace.s),
          WordText(r.desc),
          Muted(['AI가 쓴 설명이에요. 읽어 보고 보내 주세요', ...descProblems(r.desc)].join(' · '), top: AppSpace.xs, bottom: 0),
        ],
      ]),
    );
  }
}
