import 'package:fitness_app/state/demo_state.dart';
import 'package:fitness_app/state/main_tabs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 결정 12/01
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => demo.ptEnded = false);

  test('d1201-3 1차 일반 회원·둘러보기의 네 번째 탭은 내 기록, PT·끊은 회원·선생님은 그대로', () {
    demo.switchRole('user');
    expect(tabLabel(3), '내 기록');
    demo.switchRole('guest');
    expect(tabLabel(3), '내 기록');
    demo.switchRole('member');
    expect(tabLabel(3), 'PT');
    demo.switchRole('user');
    demo.ptEnded = true;
    expect(tabLabel(3), '운동일지', reason: '받은 일지를 계속 본다 (결정 d1104-1)');
    demo.switchRole('trainer');
    expect(tabLabel(3), '회원 관리');
  });
}
