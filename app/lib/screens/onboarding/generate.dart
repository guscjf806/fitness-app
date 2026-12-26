import 'package:flutter/material.dart';

import '../../config.dart';
import '../../routes.dart';
import '../../state/demo_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/failure.dart';

/// S06 기간 선택·생성
class GenerateScreen extends StatefulWidget {
  const GenerateScreen({super.key});

  @override
  State<GenerateScreen> createState() => _GenerateScreenState();
}

class _GenerateScreenState extends State<GenerateScreen> {
  bool generating = false;
  bool failed = false;

  Future<void> _generate() async {
    setState(() {
      generating = true;
      failed = false;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    if (demo.failMode == 'AI 실패') {
      if (mounted) {
        setState(() {
          generating = false;
          failed = true;
        });
      }
      return;
    }
    demo.update(() {
      // 다시 만들면 1회 센다. 조건이 바뀌어 다시 만드는 건 안전 문제라 세지 않는다 (리뷰 11/13 #3, 결정 d1107-1)
      if (demo.planMade && !demo.planOutdated && !demo.ptFree) demo.aiUsed++;
      // 처음 만든 날부터 첫 주 운동일을 넣는다. 다시 만들 때는 바꾸지 않는다 (결정 d1205-1)
      if (!demo.planMade) demo.planStartedOn = demo.today;
      demo.planMade = true;
      // 새 기간을 오늘부터 센다 (결정 d1226-1)
      demo.planPeriodFrom = demo.today;
      demo.planPeriod = demo.period;
      demo.tab = 0;
      demo.planOutdated = false;
    });
    navigator.pushNamedAndRemoveUntil(Routes.main, (_) => false);
    toastOn(messenger, '${demo.period}치 식단과 운동 루틴을 만들었어요');
  }

  @override
  Widget build(BuildContext context) {
    if (generating) {
      // 만드는 중에 뒤로 나가면 끝난 뒤 갑자기 홈으로 옮겨지니 막는다 (디자인 리뷰 11/05 #2)
      // 뒤로 눌러도 반응이 없으면 앱이 멈춘 줄 아니 알려 준다 (리뷰 11/06 #4)
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) toast(context, '만드는 중이에요. 조금만 기다려 주세요');
        },
        child: const Scaffold(
          body: Center(child: LoadingView('AI가 식단과 운동 루틴을 만들고 있어요', sub: '보통 1분 안에 끝나요. 잠시만 기다려 주세요')),
        ),
      );
    }
    if (failed) {
      return AppPage(title: '기간 선택', children: [
        FailureView(
          title: '식단·운동 루틴을 만들지 못했어요',
          onRetry: _generate,
          onLater: () => Navigator.pushNamedAndRemoveUntil(context, Routes.main, (_) => false),
        ),
      ]);
    }
    final r = demo.tdee;
    return AppPage(title: '기간 선택', children: [
      const Muted('식단과 운동 루틴을 얼마 동안 만들까요?'),
      Seg(options: const ['일주일', '한 달'], value: demo.period, onChanged: (v) => demo.update(() => demo.period = v)),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Muted('반영되는 정보', bottom: AppSpace.xxs),
          // 한 줄로 이어 쓰면 읽기 어려워 항목마다 나눈다 (디자인 리뷰 11/16 #3)
          WordText('목표 칼로리 ${formatNumber(r.target)} kcal'),
          // 같으면 바뀌는 것처럼 읽히지 않게 하나만 (디자인 리뷰 12/26 #6)
          WordText(demo.currentIntensity == demo.desiredIntensity
              ? '운동 강도 ${demo.currentIntensity}'
              : '운동 강도 지금 ${demo.currentIntensity} → 원하는 ${demo.desiredIntensity}'),
          WordText(demo.conditionText),
          if (demo.allergies.isNotEmpty || demo.allergyNote.isNotEmpty)
            WordText('빼는 음식: ${[...demo.allergies, if (demo.allergyNote.isNotEmpty) demo.allergyNote].join(', ')}'),
          if (demo.painAreas.isNotEmpty) WordText('조심할 부위: ${demo.painAreas.join(', ')}'),
        ]),
      ),
      // 무료 횟수를 쓰는지 누르기 전에 알린다 (리뷰 11/13 #3)
      if (demo.planOutdated)
        const Muted('안전을 위한 수정이라 무료 횟수를 쓰지 않아요.', top: AppSpace.s)
      else if (demo.ptFree)
        const Muted('PT 회원은 무료라 횟수를 쓰지 않아요.', top: AppSpace.s)
      else if (demo.planMade)
        Muted('무료 횟수 1회를 써요. 이번 달 ${demo.aiUsedShown} / ${AppConfig.freeMonthlyAiLimit}회 썼어요.', top: AppSpace.s)
      // 처음 만드는 건 세지 않는다는 걸 알려 망설이지 않게 (리뷰 12/02 #3)
      else
        const Muted('처음 만드는 건 무료 횟수를 쓰지 않아요.', top: AppSpace.s),
      AppButton('식단·운동 루틴 만들기', onPressed: _generate),
    ]);
  }
}
