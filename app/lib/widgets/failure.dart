import 'package:flutter/material.dart';

import '../config.dart';
import '../routes.dart';
import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// 인터넷이 끊겼을 때 화면 위에 띠로 보여 준다.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: demo,
      builder: (context, _) => demo.failMode != '오프라인'
          ? const SizedBox.shrink()
          : Material(
              color: AppColors.text,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s, horizontal: AppSpace.mPlus),
                child: Row(children: [
                  const Icon(Icons.wifi_off, size: 16, color: Colors.white),
                  const SizedBox(width: AppSpace.s),
                  Expanded(
                    child: WordText('인터넷 연결을 확인해 주세요. 연결되면 자동으로 다시 불러와요.',
                        style: AppText.small.copyWith(color: Colors.white)),
                  ),
                ]),
              ),
            ),
    );
  }
}

/// AI 생성·답변이 실패했을 때 (기획서 B6). 횟수는 차감하지 않는다.
class FailureView extends StatelessWidget {
  const FailureView({super.key, required this.title, required this.onRetry, this.onLater});
  final String title;
  final VoidCallback onRetry;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xl),
      child: Column(children: [
        // 잠깐 생긴 문제는 빨강(몸 위험) 대신 주황 (디자인 리뷰 11/16 #5, 결정 d1111-1)
        const Icon(Icons.error_outline, size: 44, color: AppColors.caution),
        const SizedBox(height: AppSpace.sPlus),
        // 큰 글씨에서 낱말 중간에서 끊기지 않게 (디자인 리뷰 11/16 #1)
        WordText(title, textAlign: TextAlign.center, style: AppText.title),
        const SizedBox(height: AppSpace.xsPlus),
        const Muted('잠시 후 다시 시도해 주세요. 이번 시도는 사용 횟수에서 빠지지 않았어요.', align: TextAlign.center),
        AppButton('다시 시도', onPressed: onRetry),
        if (onLater != null) AppButton('나중에 하기', kind: ButtonKind.soft, onPressed: onLater),
      ]),
    );
  }
}

/// 무료 횟수를 다 썼을 때. 결제를 강요하지 않도록 '기다리기'도 똑같이 누를 수 있게 둔다.
void showQuotaExhausted(BuildContext context) {
  final reset = AppConfig.nextQuotaReset(DateTime.now());
  showAppSheet<void>(
    context,
    builder: (sheetContext) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SheetTitle('이번 달 무료 횟수를 모두 썼어요'),
        const SizedBox(height: AppSpace.sPlus),
        Row(children: [
          const Expanded(child: Text('이번 달 AI 사용')),
          Muted('${AppConfig.freeMonthlyAiLimit} / ${AppConfig.freeMonthlyAiLimit}회', bottom: 0),
        ]),
        const ProgressBar(1),
        Muted('${reset.month}월 ${reset.day}일에 다시 ${AppConfig.freeMonthlyAiLimit}회가 생겨요. '
            '그동안 만들어 둔 식단·운동 루틴과 기록은 그대로 쓸 수 있어요.'),
        // 식단까지 막힌 줄 알지 않게 (결정 d1201-1, 리뷰 12/10 #5)
        const Muted('식단은 AI 답변 없이 사진·메모로 계속 기록할 수 있어요.'),
        AppButton('구독하고 계속 쓰기', onPressed: () {
          Navigator.pop(sheetContext);
          Navigator.pushNamed(context, Routes.subscribe);
        }),
        AppButton('다음 달까지 기다리기', kind: ButtonKind.soft, onPressed: () => Navigator.pop(sheetContext)),
      ]),
  );
}
