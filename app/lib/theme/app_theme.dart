import 'package:flutter/material.dart';

/// 앱의 모든 색은 여기서만 정의한다 (기획서 4번). 포인트 색은 임시값.
class AppColors {
  static const primary = Color(0xFF0E9F8E);
  static const primaryDark = Color(0xFF0A7A6D);
  static const primarySoft = Color(0xFFE3F5F2);
  static const background = Color(0xFFFFFFFF);
  static const surface = Color(0xFFF4F7F6);
  static const text = Color(0xFF14211F);
  static const textSub = Color(0xFF5B6B68);
  static const line = Color(0xFFE4EAE8);
  static const warning = Color(0xFFD9534F);

  /// 경고 글씨. 흰 배경·경고 상자에서 글자가 잘 읽히는 진한 빨강. 아이콘과 테두리는 warning (디자인 리뷰 11/04 #3)
  static const warningText = Color(0xFFB3362F);

  /// 정보 표시의 주의(소음 큼 등). 빨강(위험)과 구분되는 주황 (결정 dd1101-infotag)
  static const caution = Color(0xFFC2410C);
  static const cautionSoft = Color(0xFFFFF1E8);

  /// 경고 상자 배경
  static const warningSoft = Color(0xFFFCECEB);

  /// 웹 미리보기에서 폰 화면 바깥 배경
  static const pageBackground = Color(0xFFE9EEED);

  /// 운동한 날 달력의 불꽃 색
  static const streakFire = Color(0xFFFF7A45);

  /// 진한 청록 위의 작은 불꽃 (달력 전용). 잘 보이게 밝은 색
  static const streakFireOnDark = Color(0xFFFFD9C2);

  /// 움직이는 운동 그림의 배경색. 그림은 투명이라 여기만 바꾸면 모두 바뀐다 (사용자 요청 2026-12-30)
  static const figureBackground = Color(0xFFFFFFFF);

  /// 앱에서 그린 동작 그림의 팔다리 색 (배경은 primaryDark)
  static const figureLimb = Color(0xFFA7DCD3);

  /// 진행 막대·빈 점 배경
  static const track = Color(0xFFDBE6E3);

  /// 날 상태 색. 홈·내 기록의 최근 7일 동그라미와 내 기록 달력이 같이 쓴다 (디자인 리뷰 12/15 #1)
  /// 운동한 날 = 진한 청록, 쉬는 날(기록 인정) = 연한 청록, 안 한 날 = 회색, 오늘 = 청록 테두리
  static const dayDone = primaryDark;
  static const dayRest = primarySoft;
  static const dayEmpty = track;
  static const dayToday = primaryDark;

  /// 누르는 부품(빈 체크 동그라미 등)의 테두리. 흰 바탕과 대비 3:1 이상(약 3.4:1) (디자인 리뷰 12/02-2 #2)
  static const controlBorder = Color(0xFF7F8F8C);

  /// 흰 소셜 로그인 버튼 테두리와 글씨
  static const socialBorder = Color(0xFFD5DCDA);
  static const googleText = Color(0xFF222222);

  static const kakao = Color(0xFFFEE500);
  static const kakaoText = Color(0xFF191600);
}

/// 여백은 2·4·8·12·16·24 여섯 가지만 쓴다. 비슷한 값을 새로 만들지 않는다 (사용자 요청 2026-12-30).
/// 무엇에 쓰는지: xs 붙어 있는 글, s 같은 묶음 안·카드 사이, m 그림과 글 사이·버튼 위, l 화면과 카드의 안쪽, xl 창 위아래
class AppSpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;

  /// 화면과 창의 왼쪽·오른쪽 여백. 둘이 같아야 창이 올라와도 글 시작선이 맞는다
  static const double page = l;
  static const double sheet = page;

  /// 스크롤 맨 아래 여백
  static const double pageBottom = xl;

  /// 묶음 제목(H2) 위 여백. 바로 위 카드나 줄의 아래 여백과 합쳐 보이는 값이라 여기서만 정한다
  static const double section = 20;
}

/// 모서리 둥글기는 여기서만 정한다 (디자인 리뷰 10/31 #5)
class AppRadius {
  /// 카드·큰 상자
  static const double card = 14;

  /// 버튼·경고 상자·세트 줄
  static const double box = 12;

  /// 그래프 막대와 색 설명 네모 (디자인 리뷰 12/25 #7)
  static const double bar = 4;

  /// 입력칸·작은 칩·썸네일·진행 막대
  static const double small = 10;

  /// 확인 창·운동 진행의 동작 그림 (디자인 리뷰 11/01 #7)
  static const double medium = 16;

  /// 운동 상세의 큰 동작 그림
  static const double large = 20;
}

/// 글자 크기는 여기서만 정한다 (디자인 리뷰 10/29 #4, 10/31 #4)
class AppText {
  /// 앱 글꼴 (결정 dd1103-font). 글꼴을 직접 지정하는 곳은 이 값을 쓴다
  static const fontFamily = 'Pretendard';

  /// 데모 바·작은 안내처럼 가장 작은 글씨
  static const small = TextStyle(fontFamily: fontFamily, fontSize: 12);
  static const caption = TextStyle(fontFamily: fontFamily, fontSize: 13);

  /// 보조 설명용 회색 작은 글 (디자인 리뷰 11/21 #3)
  static const smallSub = TextStyle(fontFamily: fontFamily, fontSize: 12, color: AppColors.textSub);
  static const captionSub = TextStyle(fontFamily: fontFamily, fontSize: 13, color: AppColors.textSub);

  /// 누를 수 있는 작은 글 (식단 사진 자리 등) (디자인 리뷰 12/02-2 #5)
  static const captionLink = TextStyle(fontFamily: fontFamily, fontSize: 13, color: AppColors.primaryDark);
  static const body = TextStyle(fontFamily: fontFamily, fontSize: 14);

  /// 누르면 펼쳐지는 본문 글 ('어떻게 계산했나요?') (디자인 리뷰 12/02-2 #5)
  static const bodyAccent = TextStyle(fontFamily: fontFamily, fontSize: 14, color: AppColors.primaryDark);
  static const bodyStrong = TextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: FontWeight.w700);

  /// 남은 횟수·'고치기'처럼 청록으로 강조하는 굵은 본문 (디자인 리뷰 11/21 #2)
  static const bodyStrongAccent = TextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.primaryDark);

  /// 꺼진 상태·대신 먹을 것처럼 한 단계 물러난 회색 본문 (디자인 리뷰 11/22 #5)
  static const bodySub = TextStyle(fontFamily: fontFamily, fontSize: 14, color: AppColors.textSub);
  static const bodyStrongSub = TextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textSub);

  /// 남은 PT 0회처럼 주의가 필요한 굵은 본문 (디자인 리뷰 11/20 #4)
  static const bodyStrongCaution = TextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.caution);

  /// 달력의 '오늘'처럼 가장 작은 글씨의 청록 굵은 표시 (디자인 리뷰 11/17 #6)
  static const smallAccent = TextStyle(fontFamily: fontFamily, fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryDark);

  /// '새 일지'처럼 눈에 띄어야 하는 작은 표시 (디자인 리뷰 11/08 #2)
  static const captionAccent = TextStyle(fontFamily: fontFamily, fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryDark);

  /// '답변을 못 받았어요'처럼 잠깐 생긴 문제를 알리는 작은 주황 표시 (디자인 리뷰 11/17 #1)
  static const captionCaution = TextStyle(fontFamily: fontFamily, fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.caution);
  static const title = TextStyle(fontFamily: fontFamily, fontSize: 18, fontWeight: FontWeight.w700);
  static const number = TextStyle(fontFamily: fontFamily, fontSize: 22, fontWeight: FontWeight.w700);

  /// 큰 경고 상자 글씨
  static const warning = TextStyle(fontFamily: fontFamily, fontSize: 16, fontWeight: FontWeight.w700, height: 1.4);
  /// 경고 상자 제목 아래 설명 (디자인 리뷰 11/26 #2)
  static const warningDetail = TextStyle(fontFamily: fontFamily, fontSize: 14, height: 1.4);

  /// 화면 제목(H1), 운동 진행의 운동 이름
  static const h1 = TextStyle(fontFamily: fontFamily, fontSize: 24, fontWeight: FontWeight.w700, height: 1.3);

  /// 큰 숫자(BigNumber)
  static const bigNumber = TextStyle(fontFamily: fontFamily, fontSize: 28, fontWeight: FontWeight.w700);

  /// 시작 화면의 큰 문구
  static const display = TextStyle(fontFamily: fontFamily, fontSize: 28, fontWeight: FontWeight.w700, height: 1.3);

  /// 휴식 타이머 숫자
  static const timer = TextStyle(fontFamily: fontFamily, fontSize: 38, fontWeight: FontWeight.w700);
}

class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      surface: AppColors.background,
      error: AppColors.warning,
    );
    final roundedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.small),
      borderSide: const BorderSide(color: AppColors.line),
    );
    return ThemeData(
      useMaterial3: true,
      // 컴퓨터 브라우저에서는 기본값이 '촘촘하게'라 버튼·줄 높이가 폰보다 낮아진다. 어디서나 폰과 같게
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      // 앱 글꼴은 여기서만 정한다 (결정 dd1103-font)
      fontFamily: AppText.fontFamily,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      textTheme: const TextTheme(
        bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: AppColors.text),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.title.copyWith(color: AppColors.text),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          // 흰 글씨가 잘 읽히게 글씨가 올라가는 버튼만 짙은 청록 (결정 dd1104-button-contrast)
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.box)),
          // 버튼 글자 모양을 직접 정하면 글꼴이 빠지니 함께 지정한다
          textStyle: const TextStyle(fontFamily: AppText.fontFamily, fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      // 테두리 버튼·글자 버튼·확인 창도 여기서 한 번만 정한다 (디자인 리뷰 10/30 #4)
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryDark,
          minimumSize: const Size(0, 48),
          side: const BorderSide(color: AppColors.line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.box)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primaryDark, minimumSize: const Size(48, 48)),
      ),
      dialogTheme: DialogThemeData(
        // 아래에서 올라오는 창 제목(SheetTitle)과 같은 크기 (디자인 리뷰 12/24 #4)
        titleTextStyle: AppText.title.copyWith(color: AppColors.text),
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.medium)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.l),
        border: roundedBorder,
        enabledBorder: roundedBorder,
        focusedBorder: roundedBorder.copyWith(
            borderSide: const BorderSide(color: AppColors.primary)),
        labelStyle: const TextStyle(color: AppColors.textSub),
        // 빈칸의 예시가 적은 값처럼 보이지 않게 칸 이름과 같은 회색 (리뷰 12/26 #3)
        hintStyle: const TextStyle(color: AppColors.textSub),
        // 오류 글씨가 잘 읽히게, 좁은 칸에서도 잘리지 않게 (디자인 리뷰 11/05 #3)
        errorStyle: const TextStyle(color: AppColors.warningText),
        errorMaxLines: 3,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.background,
        indicatorColor: AppColors.primarySoft,
        // 고른 탭은 아이콘과 글씨까지 청록으로. 연한 바탕만으로는 어느 탭인지 잘 안 보인다
        labelTextStyle: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppText.smallAccent : AppText.smallSub),
        iconTheme: WidgetStateProperty.resolveWith((s) =>
            IconThemeData(size: 24, color: s.contains(WidgetState.selected) ? AppColors.primaryDark : AppColors.textSub)),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.text,
      ),
      // 아래에서 올라오는 창의 배경색은 여기서만 정한다 (디자인 리뷰 10/28 #4)
      bottomSheetTheme: const BottomSheetThemeData(backgroundColor: AppColors.background),
      // 켜진 스위치 색은 여기서만 정한다 (디자인 리뷰 11/02 #2)
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primary : null),
      ),
      // 칩 모양은 여기서 정한다. 고르는 칩은 공용 SelectChip을 쓴다 (디자인 리뷰 11/05 #4)
      chipTheme: const ChipThemeData(selectedColor: AppColors.primarySoft, shape: StadiumBorder(), showCheckmark: false),
      dividerColor: AppColors.line,
      // 접는 줄(FoldTile)과 운동 순서 창의 제목을 옆 줄의 본문과 같은 크기로. 정하지 않으면 플러터 기본 16이 나온다 (디자인 리뷰 01/01 #3)
      listTileTheme: ListTileThemeData(titleTextStyle: AppText.body.copyWith(height: 1.5, color: AppColors.text)),
    );
  }
}
