import 'package:flutter/material.dart';

import '../../logic/log_memo.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// 카톡 메모처럼 한 칸에 적고 [종목으로 정리하기]를 누르는 카드 (사용자 요청 2026-12-28)
class LogMemoCard extends StatelessWidget {
  const LogMemoCard({
    super.key,
    required this.memo,
    required this.read,
    required this.member,
    required this.onChanged,
    required this.onRead,
    required this.onReopen,
    required this.onWrite,
    required this.writing,
  });
  final String memo;

  /// 정리한 결과. 정리하기 전이면 null
  final MemoResult? read;

  /// 지금 일지를 쓰는 회원
  final String member;
  final ValueChanged<String> onChanged;
  final VoidCallback onRead;
  final VoidCallback onReopen;

  /// 종목으로 정리하고 AI가 설명까지 쓴다
  final VoidCallback onWrite;
  final bool writing;

  @override
  Widget build(BuildContext context) {
    final r = read;
    if (r != null) {
      final other = r.member != null && r.member != member;
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.m),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: WordText('메모를 ${r.items.length}종목으로 정리했어요', style: AppText.bodyStrong)),
            EndTextButton('메모 고치기', onPressed: onReopen),
          ]),
          // 다른 회원의 메모를 잘못 붙이면 그 회원에게 가지 않게 알린다
          if (other) WarningBox("메모에는 '${r.member}'님이라고 적혀 있어요", top: 0, detail: '지금은 $member 회원님 일지예요. 받는 회원이 맞는지 확인해 주세요.'),
          if (r.unknown.isNotEmpty)
            WarningBox('알아듣지 못한 줄이 있어요', top: other ? AppSpace.s : 0, caution: true, detail: r.unknown.map((x) => "'$x'").join('\n')),
        ]),
      );
    }
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const WordText('메모처럼 적기', style: AppText.bodyStrong),
        const Muted('카톡에 적던 대로 쓰거나 붙여 넣으세요. AI가 종목마다 설명을 써서 일지로 만들어요.'),
        TextFormField(
          initialValue: memo,
          minLines: 4,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
              labelText: '오늘 한 운동',
              hintText: '1. 런지\n12개,12개,10개\n2. 스쿼트\n20키로 15개 3세트',
              hintMaxLines: 4,
              floatingLabelBehavior: FloatingLabelBehavior.always,
              alignLabelWithHint: true),
          onChanged: onChanged,
        ),
        AppButton(writing ? 'AI가 쓰고 있어요' : 'AI로 일지 쓰기', top: AppSpace.s, onPressed: writing ? null : onWrite),
        // AI 없이 종목과 세트만 나눌 때
        AppButton('종목으로 정리하기', kind: ButtonKind.soft, top: AppSpace.s, onPressed: writing ? null : onRead),
      ]),
    );
  }
}
