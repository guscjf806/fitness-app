/// 숫자를 화면 글자로 바꾸는 함수 (디자인 리뷰 12/22 #6)
library;

/// 2590 → '2,590'
String formatNumber(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// '2,120 kcal'. 큰 글씨에서 단위만 다음 줄로 떨어지지 않게 줄이 안 바뀌는 빈칸으로 잇는다 (디자인 리뷰 12/31 #6)
String kcalText(int n) => '${formatNumber(n)}\u00A0kcal';

/// '12월 25일'
String formatMonthDay(DateTime d) => '${d.month}월 ${d.day}일';

/// 그래프처럼 좁은 자리의 '12/25'
String formatShortDay(DateTime d) => '${d.month}/${d.day}';
