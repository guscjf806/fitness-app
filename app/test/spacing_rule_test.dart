import 'dart:io';

import 'package:fitness_app/theme/app_theme.dart';
import 'package:fitness_app/widgets/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 화면마다 여백이 조금씩 달라지지 않게 지키는 규칙 (사용자 요청 2026-12-30)
void main() {
  test('여백은 숫자로 적지 않고 AppSpace를 쓴다', () {
    final raw = RegExp(r'EdgeInsets\.\w+\([^()]*(?<![\w.])[1-9]\d*(\.\d+)?(?![\w.])[^()]*\)|const SizedBox\((height|width): \d');
    final found = [
      for (final dir in ['lib/screens', 'lib/widgets'])
        for (final f in Directory(dir).listSync(recursive: true).whereType<File>())
          for (final (i, line) in f.readAsLinesSync().indexed)
            if (raw.hasMatch(line)) '${f.path}:${i + 1} ${line.trim()}',
    ];
    expect(found, isEmpty, reason: 'theme/app_theme.dart의 AppSpace 값으로 바꿔 주세요');
  });

  testWidgets('화살표·스위치·글자 버튼·체크 동그라미는 같은 오른쪽 끝선에 선다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TabBody(children: [
          const LineRow(left: Text('가'), right: Text('글자')),
          SwitchRow(title: '나', value: true, onChanged: (_) {}),
          LineRow(left: const Text('다'), right: EndTextButton('버튼', onPressed: () {})),
          LineRow(left: const Text('라'), hasControl: true, right: CheckButton(true, onPressed: () {})),
        ]),
      ),
    ));
    final edge = tester.getRect(find.text('글자')).right;
    expect(edge, 800 - AppSpace.page);
    expect(tester.getRect(find.byType(CheckCircle)).right, closeTo(edge, .5));
    expect(tester.getRect(find.byWidgetPredicate((w) => w is Text && w.semanticsLabel == '버튼')).right, closeTo(edge, .5));
    expect(tester.getRect(find.byType(Switch)).right, closeTo(edge, .5));
    expect(tester.getSize(find.byType(Switch)).width, 52, reason: '그려지는 폭과 같아야 안쪽으로 들어가 보이지 않는다');
    expect(tester.getSize(find.byType(CheckButton)).width, greaterThanOrEqualTo(48));
  });
}
