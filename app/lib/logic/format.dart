/// 숫자를 화면 글자로 바꾸는 함수 (디자인 리뷰 12/22 #6)
library;

/// 2590 → '2,590'
String formatNumber(int n) => n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
