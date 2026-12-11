import 'package:flutter/material.dart';

import '../services/auth_service.dart';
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

  /// 그 칩이 이미 골라져 있는지. 회원 화면 칩은 PT 회원일 때도 켜져 있다
  static bool _isCurrent(String role) => switch (role) {
        'guest' => demo.isGuest,
        'trainer' => demo.role == 'trainer',
        _ => !demo.isGuest && demo.role != 'trainer',
      };

  void _switch(BuildContext context, String role) {
    // 이미 골라진 칩을 다시 누르면 아무것도 하지 않는다. 화면이 처음으로 튕기지 않게 (디자인 리뷰 12/11 #1)
    if (_isCurrent(role)) return;
    demo.switchRole(role);
    if (role != 'guest' && !AuthService.signedIn) toast(context, '예시 계정으로 보는 화면이에요. 내 계정으로 쓰려면 카카오·구글로 로그인해 주세요');
  }

  // 홈에 const로 들어가 있어 홈이 다시 그려져도 이 줄은 그대로 남는다.
  // 로그인 확인이 끝나면 '로그인 전' 칩이 사라지게 데모 상태를 직접 듣는다 (리뷰 12/11 #1)
  @override
  Widget build(BuildContext context) => watch(() => _build(context));

  Widget _build(BuildContext context) {
    final trainer = demo.role == 'trainer';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: Wrap(
        spacing: AppSpace.xsPlus,
        runSpacing: AppSpace.xsPlus,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('임시 화면 전환', style: AppText.small.copyWith(color: AppColors.textSub)),
          // 실제 로그인 없이 보면 예시 계정이라고 알리고, 로그인 전 화면으로 돌아갈 길도 둔다.
          // 다른 사람이 주소를 열었을 때 누군가의 계정으로 들어간 줄 알지 않게 (사용자 요청 2026-12-10)
          if (!AuthService.signedIn) SelectChip('로그인 전', selected: demo.isGuest, onSelected: (_) => _switch(context, 'guest')),
          SelectChip('회원 화면', selected: _isCurrent('user'), onSelected: (_) => _switch(context, 'user')),
          SelectChip('선생님 화면', selected: trainer, onSelected: (_) => _switch(context, 'trainer')),
        ],
      ),
    );
  }
}
