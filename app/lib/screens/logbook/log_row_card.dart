import 'package:flutter/material.dart';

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
    required this.showHeader,
    required this.onChanged,
    required this.onRemove,
    required this.onAddVideo,
    required this.onRemoveVideo,
  });
  final LogRow row;
  final int index;

  /// 줄이 여러 개일 때만 '종목 N'과 [빼기]를 보인다
  final bool showHeader;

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
    final big = MediaQuery.textScalerOf(context).scale(1) >= 1.6;
    final weight = NumField(label: '무게', suffix: 'kg', hint: '60', value: r.kg, onChanged: (v) => _set(() => r.kg = v));
    final reps = NumField(key: ValueKey('${r.hashCode}-${r.isHold}'), label: r.isHold ? '시간(초)' : '횟수', hint: r.isHold ? '30' : '8', decimal: false, value: r.reps, onChanged: (v) => _set(() => r.reps = v));
    final sets = NumField(label: '세트', hint: '4', decimal: false, value: r.sets, onChanged: (v) => _set(() => r.sets = v));
    return AppCard(
      child: Column(children: [
        if (showHeader)
          Row(children: [
            Expanded(child: Text('종목 ${index + 1}', style: AppText.bodyStrong)),
            DangerTextButton('빼기', onPressed: onRemove),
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
                    const SizedBox(width: AppSpace.sPlus),
                  ],
                  Expanded(
                    child: WordText(r.exercise ?? '종목을 골라 주세요',
                        style: r.exercise == null ? const TextStyle(color: AppColors.textSub) : null),
                  ),
                ]),
              ),
        Align(
          alignment: Alignment.centerRight,
          child: SelectChip('직접 입력', selected: r.custom, onSelected: (v) => _set(() {
            // 고른 종목 이름을 미리 채워 영상 이름이 비지 않게 (리뷰 11/29 #3)
            if (v && r.customName.trim().isEmpty && r.exercise != null) r.customName = r.exercise!;
            r.custom = v;
          })),
        ),
        const SizedBox(height: AppSpace.m),
        // 휴대폰에서 숫자 자판이 뜨게 공용 숫자 칸으로 (디자인 리뷰 11/01 #2)
        // 아주 큰 글씨에서는 무게 칸이 잘리지 않게 한 줄을 다 쓰고, 횟수·세트는 아래 줄로 (디자인 리뷰 11/29 #1)
        if (big) ...[
          weight,
          const SizedBox(height: AppSpace.s),
          Row(children: [Expanded(child: reps), const SizedBox(width: AppSpace.s), Expanded(child: sets)]),
        ] else
          Row(children: [
            Expanded(child: weight),
            const SizedBox(width: AppSpace.s),
            Expanded(child: reps),
            const SizedBox(width: AppSpace.s),
            Expanded(child: sets),
          ]),
        const Align(
          alignment: Alignment.centerLeft,
          child: Muted('맨몸이면 무게 칸을 비워 두세요', top: AppSpace.xs, bottom: 0),
        ),
        for (var j = 0; j < r.videos.length; j++)
          LineRow(
            left: WordText(r.videoLabel(r.videos[j])),
            right: DangerTextButton('빼기', onPressed: () => onRemoveVideo(j)),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            icon: Icon(Icons.videocam_outlined, size: scaledIcon(context, 18, max: 32)),
            label: const Text('영상 추가'),
            onPressed: onAddVideo,
          ),
        ),
      ]),
    );
  }
}
