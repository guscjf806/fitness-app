// 탭 화면을 새 인스턴스로 만들어야 데모 상태가 바뀔 때 다시 그려진다.
// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';

import '../state/demo_state.dart';
import '../state/main_tabs.dart';
import '../widgets/common.dart';
import '../widgets/stale_session.dart';
import 'exercise.dart';
import 'home.dart';
import 'logbook.dart';
import 'meal.dart';
import 'profile.dart';
import 'records.dart';
import 'workout.dart';

/// 하단 탭 5개: 홈 / 식단 / 운동 / 운동일지 / 내 정보
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  Widget _logbookTab() => recordsTab
      ? RecordsScreen(asTab: true) // 결정 d1201-3
      : switch (demo.role) {
        'trainer' => MemberManageTab(), // S18
        'member' => LogListTab(), // S13
        // S12. 로그인한 회원이 연결을 끊었으면 받은 일지를 계속 본다
        _ => demo.ptEnded && !demo.isGuest ? LogListTab() : LogIntroTab(),
      };

  @override
  Widget build(BuildContext context) {
    return watch(() {
      // 선생님은 운동 탭이 종목 찾아보기, 네 번째는 '회원 관리' (결정 d1107-4). 보이는 탭·이름·아이콘은 state/main_tabs.dart
      final trainer = demo.role == 'trainer';
      final tabs = [
        HomeTab(),
        MealTab(),
        trainer ? ExerciseBrowseTab() : WorkoutTab(),
        _logbookTab(),
        ProfileTab(),
      ];
      final visible = visibleTabs;
      final current = currentTab;
      return Scaffold(
        // 어제 하던 운동이 남아 있으면 앱을 열 때 묻는다 (결정 d1206-1)
        body: StaleSessionAsk(child: SafeArea(child: tabs[current])),
        bottomNavigationBar: NavigationBar(
          selectedIndex: visible.indexOf(current),
          onDestinationSelected: (i) => demo.update(() => demo.tab = visible[i]),
          destinations: [
            for (final i in visible)
              NavigationDestination(icon: Icon(tabIcon(i).$1), selectedIcon: Icon(tabIcon(i).$2), label: tabLabel(i)),
          ],
        ),
      );
    });
  }
}
