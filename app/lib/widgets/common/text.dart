/// 공용 부품: 제목·안내 글자 (H1, Muted, BulletList 등)
library;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 한글이 단어 중간(예: '받/아요')에서 줄바꿈되지 않게, 단어 안 글자 사이에
/// 보이지 않는 '줄바꿈 금지' 표시(U+2060)를 넣는다. 띄어쓰기에서만 줄이 바뀐다 (디자인 리뷰 11/03 #1)
/// 줄바꿈(\n)은 그대로 둔다 (디자인 리뷰 11/27 #1)
String keepWords(String text) =>
    text.split('\n').map((line) => line.split(' ').map((w) => w.characters.join('\u2060')).join(' ')).join('\n');

/// 아주 큰 글씨(1.6배 이상)인지. 칸을 위아래로 쌓는 기준을 한곳에서 정한다 (디자인 리뷰 11/30 #5)
bool isLargeText(BuildContext context) => MediaQuery.textScalerOf(context).scale(1) >= 1.6;

/// 글씨 크기를 따라 커지는 아이콘 크기. [max]가 있으면 그 크기까지만 (디자인 리뷰 11/28 #2)
double scaledIcon(BuildContext context, double base, {double? max}) {
  final size = MediaQuery.textScalerOf(context).scale(base);
  return max == null ? size : size.clamp(base, max).toDouble();
}

/// 단어 중간에서 줄이 바뀌지 않는 글 (디자인 리뷰 11/06 #3). 화면 낭독은 원문으로 읽는다
class WordText extends StatelessWidget {
  const WordText(this.text, {super.key, this.style, this.textAlign});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(keepWords(text), semanticsLabel: text, style: style, textAlign: textAlign);
}

class H1 extends StatelessWidget {
  const H1(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xsPlus, bottom: AppSpace.s),
        child: WordText(text, style: AppText.h1),
      );
}

/// 아래에서 올라오는 창(바텀시트)의 제목 (디자인 리뷰 10/28 #4)
/// 제목 아래 간격을 여기서 한 번에 정한다. 창마다 제각각이던 간격을 맞춤 (디자인 리뷰 12/13 #1)
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key, this.bottom = AppSpace.sPlus});
  final String text;

  /// 일부러 넓히거나(휴식 타이머) 바로 아래에 부제가 붙는 창(수업 취소)만 따로 준다
  final double bottom;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: WordText(text, style: AppText.title),
      );
}

class H2 extends StatelessWidget {
  const H2(this.text, {super.key, this.top = 18, this.icon});
  final String text;
  final double top;

  /// 제목 앞 작은 아이콘. 홈처럼 묶음이 여러 개인 화면에서 눈에 잘 띄게 (사용자 요청 2026-12-07)
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: AppSpace.s),
        child: icon == null
            ? WordText(text, style: AppText.title)
            : Row(children: [
                Icon(icon, size: scaledIcon(context, 22, max: 36), color: AppColors.primary),
                const SizedBox(width: AppSpace.xsPlus),
                Expanded(child: WordText(text, style: AppText.title)),
              ]),
      );
}

class Muted extends StatelessWidget {
  const Muted(this.text, {super.key, this.top = 0, this.bottom = AppSpace.s, this.align});
  final String text;

  /// 위 여백. 'Padding(top: …) + Muted'로 감싸지 않게 (디자인 리뷰 11/03 #6)
  final double top;
  final double bottom;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: bottom),
        child: Text(keepWords(text),
            semanticsLabel: text,
            textAlign: align,
            style: AppText.caption.copyWith(color: AppColors.textSub)),
      );
}

class BigNumber extends StatelessWidget {
  const BigNumber(this.text, {super.key});
  final String text;

  @override
  // 큰 글씨에서 '원'·'kcal'만 다음 줄로 떨어지지 않게 낱말 단위로 줄을 바꾼다 (디자인 리뷰 12/22 #3)
  Widget build(BuildContext context) => WordText(text, style: AppText.bigNumber.copyWith(color: AppColors.primaryDark));
}

/// 고르기 버튼(Seg) 위의 질문 라벨: 굵은 제목 + 회색 설명 (디자인 리뷰 11/02 #3)
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.sub});
  final String text;
  final String? sub;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 큰 글씨에서 단어 중간에서 줄이 바뀌지 않게 (디자인 리뷰 12/22 #4)
          WordText(text, style: AppText.bodyStrong),
          if (sub != null) Muted(sub!, bottom: 0),
        ]),
      );
}

/// 번호 동그라미가 붙는 목록 (운동 하는 방법 등) (디자인 리뷰 11/09 #3)
class NumberedList extends StatelessWidget {
  const NumberedList(this.items, {super.key});
  final List<String> items;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sPlus),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
                child: Text('${i + 1}', style: AppText.captionAccent),
              ),
              const SizedBox(width: AppSpace.sPlus),
              Expanded(child: WordText(items[i])),
            ]),
          ),
      ]);
}

/// 앞에 체크 아이콘이 붙는 목록 (혜택 안내 등) (디자인 리뷰 11/02 #5)
class BulletList extends StatelessWidget {
  const BulletList(this.items, {super.key});
  final List<String> items;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpace.xsPlus),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // 글씨 크기를 따라 체크도 커지게 (디자인 리뷰 12/02 #3)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.xxs),
                child: Icon(Icons.check_circle, size: scaledIcon(context, 18, max: 32), color: AppColors.primary),
              ),
              const SizedBox(width: AppSpace.s),
              Expanded(child: Text(keepWords(items[i]), semanticsLabel: items[i])),
            ]),
          ),
      ]);
}

class Disclaimer extends StatelessWidget {
  const Disclaimer({super.key, this.text = 'AI가 만든 식단과 운동 루틴은 의료 조언이 아닙니다.'});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(top: AppSpace.sPlus), child: Muted(text));
}

/// 이름 뒤에 받침에 맞춰 '을'이나 '를'을 붙인다. 한글로 끝나지 않으면 '을(를)' 그대로 (디자인 리뷰 12/17 #5)
String withObjectParticle(String name) {
  final last = name.isEmpty ? 0 : name.codeUnitAt(name.length - 1);
  if (last < 0xAC00 || last > 0xD7A3) return '$name을(를)';
  return (last - 0xAC00) % 28 == 0 ? '$name를' : '$name을';
}

String formatNumber(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
