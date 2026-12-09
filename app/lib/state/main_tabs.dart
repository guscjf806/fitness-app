/// 아래 탭 번호(demo.tab)별 이름·아이콘과 지금 보이는 탭.
/// 탭 줄(main_shell.dart)과 '의견 남기기' 창이 같이 쓴다 (디자인 리뷰 12/08 #1, 12/09 #4)
library;

import 'package:flutter/material.dart';

import 'demo_state.dart';

bool get _trainer => demo.role == 'trainer';

/// PT 회원은 예약과 일지를 한 탭에 'PT'로 (PT 탭 나누기, 결정 A)
bool get _ptTab => demo.role == 'member' && !demo.ptEnded;

/// 보이는 탭 번호. 선생님은 식단 탭 없이 (결정 d1107-4). 탭 번호(demo.tab)는 그대로 두고 보이는 칸만 고른다
List<int> get visibleTabs => _trainer ? const [0, 2, 3, 4] : const [0, 1, 2, 3, 4];

/// 지금 보이는 탭 번호. 안 보이는 탭을 가리키면 홈
int get currentTab => visibleTabs.contains(demo.tab) ? demo.tab : 0;

/// 탭 이름
String tabLabel(int i) => switch (i) {
      0 => '홈',
      1 => '식단',
      2 => '운동',
      3 => _trainer
          ? '회원 관리'
          : _ptTab
              ? 'PT'
              : '운동일지',
      _ => '내 정보',
    };

/// 탭 아이콘 (평소, 골랐을 때)
(IconData, IconData) tabIcon(int i) => switch (i) {
      0 => (Icons.home_outlined, Icons.home),
      1 => (Icons.restaurant_outlined, Icons.restaurant),
      2 => (Icons.fitness_center_outlined, Icons.fitness_center),
      3 => _trainer
          ? (Icons.groups_outlined, Icons.groups)
          : _ptTab
              ? (Icons.calendar_month_outlined, Icons.calendar_month)
              : (Icons.menu_book_outlined, Icons.menu_book),
      _ => (Icons.person_outline, Icons.person),
    };
