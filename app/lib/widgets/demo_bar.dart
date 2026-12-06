import 'package:flutter/material.dart';

import '../state/demo_state.dart';
import '../theme/app_theme.dart';
import 'common.dart';

const failModes = ['정상', 'AI 실패', '횟수 소진', '오프라인', '코드 틀림', '코드 만료', '코드 사용됨'];

/// 목업 전용: 사용자 역할을 바꿔 가며 화면을 확인한다. 실제 앱에는 없다.
class DemoBar extends StatelessWidget {
  const DemoBar({super.key});

  static const roles = {
    'guest': '비회원',
    'user': '일반 회원',
    'member': 'PT 회원',
    'trainer': '선생님',
  };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ListenableBuilder(
        listenable: demo,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s, horizontal: AppSpace.m),
          child: Wrap(
            spacing: AppSpace.xsPlus,
            runSpacing: AppSpace.xsPlus,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('데모 보기 모드',
                  style: AppText.small.copyWith(color: AppColors.textSub)),
              for (final e in roles.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: demo.role == e.key,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  selectedColor: AppColors.primary,
                  labelStyle: AppText.small.copyWith(
                      color: demo.role == e.key ? Colors.white : AppColors.text),
                  shape: const StadiumBorder(),
                  onSelected: (_) => demo.switchRole(e.key),
                ),
              // 누를 때마다 실패 상황이 바뀐다 (기획서 B6, 무료 횟수 소진, 오프라인 확인용)
              ActionChip(
                avatar: const Icon(Icons.bug_report_outlined, size: 16),
                label: Text('상황: ${demo.failMode}'),
                visualDensity: VisualDensity.compact,
                labelStyle: AppText.small.copyWith(
                    color: demo.failMode == '정상' ? AppColors.text : AppColors.warning),
                shape: const StadiumBorder(),
                onPressed: () {
                  const modes = failModes;
                  demo.update(() => demo.failMode = modes[(modes.indexOf(demo.failMode) + 1) % modes.length]);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 데모 줄을 숨겼을 때 홈 맨 위에 두는 임시 전환 (사용자 요청 2026-12-07). 실제 앱에는 없다
class HomeRoleSwitch extends StatelessWidget {
  const HomeRoleSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final trainer = demo.role == 'trainer';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Wrap(
        spacing: AppSpace.xsPlus,
        runSpacing: AppSpace.xsPlus,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('임시 화면 전환', style: AppText.small.copyWith(color: AppColors.textSub)),
          SelectChip('회원 화면', selected: !demo.isGuest && !trainer, onSelected: (_) => demo.switchRole('user')),
          SelectChip('선생님 화면', selected: trainer, onSelected: (_) => demo.switchRole('trainer')),
        ],
      ),
    );
  }
}
