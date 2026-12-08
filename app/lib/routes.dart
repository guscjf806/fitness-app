// 화면마다 새 인스턴스를 만들어야 데모 상태가 바뀔 때 다시 그려진다.
// ignore_for_file: prefer_const_constructors

import 'package:flutter/material.dart';

import 'screens/exercise.dart';
import 'screens/logbook.dart';
import 'screens/main_shell.dart';
import 'screens/meal.dart';
import 'screens/onboarding.dart';
import 'screens/profile.dart';
import 'screens/pt_booking.dart';
import 'screens/records.dart';
import 'screens/session.dart';
import 'widgets/common.dart';

/// 화면 주소. 주석의 S번호는 기획서 3번 화면 목록과 같다.
class Routes {
  static const start = '/'; // S01
  static const body = '/body'; // S02
  static const condition = '/condition'; // S03
  static const condition2 = '/condition/food-body'; // S03-2
  static const result = '/result'; // S04
  static const login = '/login'; // S05
  static const consent = '/consent'; // S05-1
  static const generate = '/generate'; // S06
  static const main = '/main'; // S07, S08, S11, S12/S13/S18, S15 (하단 탭)
  static const mealPost = '/meal/post'; // S09
  static const mealReply = '/meal/reply'; // S10
  static const logDetail = '/log/detail'; // S14
  static const ptCode = '/pt-code'; // S16
  static const subscribe = '/subscribe'; // S17
  static const logWrite = '/log/write'; // S19
  static const records = '/records'; // S20
  static const exercisePick = '/exercise/pick'; // S21
  static const exerciseDetail = '/exercise/detail'; // S22
  static const session = '/workout/session'; // S23
  static const ptBooking = '/pt/booking'; // S24 수업 예약 (연습용)
  static const ptSchedule = '/pt/schedule'; // S25 수업 일정 (연습용)

  /// '의견 남기기' 창에 보여 줄 쉬운 화면 이름 (디자인 리뷰 12/08 #1)
  static const screenNames = <String, String>{
    start: '시작',
    body: '몸 정보',
    condition: '운동 강도와 조건',
    condition2: '식단·몸 상태',
    result: '내 칼로리',
    login: '로그인',
    consent: '시작하기 전에',
    generate: '루틴 만들기',
    mealPost: '식단 올리기',
    mealReply: 'AI 답변',
    logDetail: '운동일지 보기',
    ptCode: 'PT 코드 입력',
    subscribe: '구독',
    logWrite: '일지 작성',
    records: '내 기록',
    exercisePick: '운동 고르기',
    exerciseDetail: '운동 설명',
    session: '운동 진행',
    ptBooking: '수업 예약',
    ptSchedule: '수업 일정',
  };

  static final table = <String, WidgetBuilder>{
    start: (_) => watch(() => StartScreen()),
    body: (_) => watch(() => BodyInfoScreen()),
    condition: (_) => watch(() => ConditionScreen()),
    condition2: (_) => watch(() => FoodBodyScreen()),
    result: (_) => watch(() => ResultScreen()),
    login: (_) => watch(() => LoginScreen()),
    consent: (_) => watch(() => ConsentScreen()),
    generate: (_) => watch(() => GenerateScreen()),
    main: (_) => watch(() => MainShell()),
    mealPost: (_) => watch(() => MealPostScreen()),
    mealReply: (_) => watch(() => MealReplyScreen()),
    logDetail: (_) => watch(() => LogDetailScreen()),
    ptCode: (_) => watch(() => PtCodeScreen()),
    subscribe: (_) => watch(() => SubscribeScreen()),
    logWrite: (_) => watch(() => LogWriteScreen()),
    records: (_) => watch(() => RecordsScreen()),
    exercisePick: (_) => watch(() => ExercisePickerScreen()),
    exerciseDetail: (_) => watch(() => ExerciseDetailScreen()),
    session: (_) => watch(() => WorkoutSessionScreen()),
    ptBooking: (_) => watch(() => PtBookingScreen()),
    ptSchedule: (_) => watch(() => PtScheduleScreen()),
  };
}
