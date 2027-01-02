/// 출시 직전에 바꿀 수 있는 값은 여기에만 둔다 (기획서 7번).
class AppConfig {
  /// 앱 이름. 스토어 등록·홍보 전에 상표 확인을 마친다 (2026-11-09 사용자 결정)
  static const appName = '무브노트';

  /// 트레이너 기능(PT 코드 연결, 운동일지, 수업 예약)을 일반 회원 화면에 보여 줄지.
  /// 1차는 일반 회원만 출시해 꺼 둔다. 2차에 true로 바꾸면 다시 보인다 (사용자 결정 2026-11-30, 리뷰 12/01 #1)
  /// 목업의 데모 바로 고르는 선생님·PT 회원 화면은 2차 준비를 위해 그대로 둔다
  static const trainerFeatures = false;

  /// 화면 맨 위 '데모 보기 모드' 줄을 보여 줄지. 평소에는 끄고, 선생님은 로그인한 계정으로 알아본다 (상사 의견 12/21)
  /// 상사·테스트하는 분이 볼 때 깔끔하게. 역할·실패 상황을 다 바꿔 보려면 true
  static const showDemoBar = false;

  /// 내 정보 > 도움·약관에 '테스트 버전 의견 남기기' 줄을 보여 줄지 (사용자 요청 2026-12-07, 2026-12-29에 화면 맨 위에서 옮김). 출시 전에 false
  static const feedbackRow = true;

  /// 일반(무료) 회원의 월 AI 사용 횟수 (식단·운동 루틴 생성 + 식단 AI 답변). 확정 5회 (사용자 결정 2026-11-19)
  static const freeMonthlyAiLimit = 5;

  /// 구독 회원의 월 AI 사용 횟수. 하루 한 번꼴, AI 비용이 구독료를 넘지 않게 (결정 d1201-2)
  static const subscribedMonthlyAiLimit = 30;

  /// 수업 일지 영상 보관 기간: PT 중에는 계속 두고, PT가 끝난 날부터 30일 뒤 지운다 (사용자 결정 2026-11-19)
  static const videoKeepDays = 30;

  /// 쉬기 모드 최대 기간 (사용자 결정 2026-11-19)
  static const restModeMaxDays = 7;

  /// 한 세트에 적을 수 있는 무게(kg)와 횟수·초. 잘못 누른 숫자가 그래프를 망치지 않게 (리뷰 01/02 #5)
  static const maxSetKg = 500;
  static const maxSetReps = 999;

  /// 몸무게가 바뀌어 목표 칼로리가 이만큼(kcal) 이상 달라졌을 때만 식단·루틴을 새로 만들지 묻는다 (리뷰 12/27 #3)
  static const replanKcalGap = 50;

  /// 무료 횟수가 다시 채워지는 날: 매월 1일 (확정, 기획서 12번 B8)
  static DateTime nextQuotaReset(DateTime now) => DateTime(now.year, now.month + 1, 1);

  /// 무료 회원의 월 기록 지키기권(스트릭 프리즈) 횟수. 초안 값
  static const freeMonthlyFreezes = 1;

  /// 구독 가격(원). 월 2,900원 (사용자 결정 2026-11-19), 연 29,000원 = 약 2달 할인 (사용자 결정 2026-11-22)
  static const monthlyPrice = 2900;
  static const yearlyPrice = 29000;

  /// Supabase 연결 정보. 공개용 키라 앱에 넣어도 된다 (데이터는 RLS가 지킨다)
  static const supabaseUrl = 'https://feqxciztzgadnvamwakv.supabase.co';
  static const supabasePublishableKey = 'sb_publishable_XQscU0ZAjgeQup9hfgM7ZQ_syv2RkR1';

  /// 카카오 네이티브 앱 키. 앱 안에 들어가는 공개용 값이다 (REST API 키·클라이언트 시크릿과 다름, 결정 d1105-1)
  static const kakaoNativeAppKey = '61af430dbe6ecd7ebf85305f218afb13';

  /// 구글 iOS 클라이언트 ID. 앱 안에 들어가는 공개용 값이다 (결정 d1105-1)
  static const googleIosClientId = '886730617819-2ipfquhk4rn8ok7t4n6sfe1kov2r1geq.apps.googleusercontent.com';

  /// 소셜 로그인을 마치고 폰 앱으로 돌아오는 주소 (iOS Info.plist·안드로이드 매니페스트와 같아야 한다)
  static const loginRedirect = 'com.guscjf806.fitnessapp://login-callback';

  /// 내 정보 '문의하기'와 '카카오톡으로 PT 문의하기'를 누르면 여는 카카오톡 채널 대화방 주소 (결정 d1104-5). 채널 movenote, 2026-11-19 사용자가 만듦
  static const kakaoChannelUrl = 'https://pf.kakao.com/_axdVvX/chat';

  /// 운동 그림 출처 (OpenReps, CC BY 4.0). 라이선스 때문에 앱 화면에 꼭 보여야 한다. 몇 개는 색과 자세를 고쳐서 그것도 적는다
  static const figureCredit = 'Exercise animations by OpenReps (CC BY 4.0), resized and edited';
  static const figureCreditUrl = 'https://github.com/murillowelsi/openreps';

  /// 앱 전용 문의 이메일 (2026-11-24 사용자가 만듦). 처리방침·스토어 등록에 쓴다. 앱 화면의 '문의하기'는 없앴다 (2026-12-23)
  static const supportEmail = 'movenote_@naver.com';

  /// 내 정보에 보이는 앱 버전. pubspec.yaml의 version과 같이 바꾼다
  static const appVersion = '1.0.0';

  /// 한 번에 고를 수 있는 운동 수
  static const maxExercisePick = 10;

  /// '먹었어요'에서 고른 양에 곱하는 값. 식단표 칼로리 × 이 값 (결정 d1112-2, 초안 값)
  static const mealAmountFactors = {'조금': 0.5, '다 먹음': 1.0, '더 먹음': 1.3};

  /// 일주일 식비를 직접 적을 수 있는 범위(원). 금액 버튼은 식단마다 다르다 (logic/meal_cost.dart budgetChoices)
  static const minWeeklyBudget = 10000;
  static const maxWeeklyBudget = 1000000;

  /// PT 회원은 앱이 무료. PT가 끝난 뒤 이 날수만큼 더 무료로 쓰고 구독으로 넘어간다 (사용자 결정 2026-11-19)
  static const ptGraceDays = 7;

  /// 남은 PT가 이만큼 이하면 회원·선생님 화면에 미리 알린다 (결정 d1121-2)
  static const ptLowLeft = 2;

  /// 무료로 쓰는 PT 회원이 하루에 올릴 수 있는 식단 사진 수. 너무 많이 써서 비용이 커지지 않게 (사용자 결정 2026-11-19)
  static const ptDailyPhotoLimit = 10;

  /// 이벤트·혜택(광고성) 알림을 보내지 않는 밤 시간: 21시부터 다음 날 8시 전까지 (결정 d1117-1)
  static const marketingQuietStartHour = 21;
  static const marketingQuietEndHour = 8;

  /// PT 예약 (docs/PT예약_설계.md, 결정 d1117-pt1~5). 선생님이 이 시간 안에 답하지 않으면 자동 거절
  static const ptAutoRejectHours = 5;

  /// 수업 몇 시간 전까지 무료로 취소할 수 있는지. 지나면 1회 차감 (결정 d1117-pt2·pt3)
  static const ptFreeCancelHours = 24;

  /// 오늘부터 며칠 앞까지 신청할 수 있는지 (결정 d1117-pt4)
  static const ptBookingDays = 14;

  /// 선생님이 열고 닫을 수 있는 수업 시각(시). 목업에서 처음 열려 있는 시각은 ptDefaultOpenHours
  static const ptLessonHours = [6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22];
  static const ptDefaultOpenHours = [7, 8, 12, 18, 19, 20, 21];
}
