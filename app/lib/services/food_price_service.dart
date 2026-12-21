import 'package:supabase_flutter/supabase_flutter.dart';

import '../logic/meal_cost.dart';
import '../state/demo_state.dart';
import 'auth_service.dart';

/// 서버 가격표(food_prices, 누구나 읽기만)를 앱을 켤 때 한 번 받는다. 회원 정보는 보내지 않는다.
/// 못 받으면 앱에 넣어 둔 가격을 그대로 쓴다
Future<void> loadFoodPrices() async {
  if (!AuthService.enabled) return;
  try {
    final rows = await Supabase.instance.client.from('food_prices').select('name, price_per_100g').timeout(const Duration(seconds: 10));
    demo.update(() {
      for (final r in rows) {
        foodPrices[r['name'] as String] = (r['price_per_100g'] as num).toDouble();
      }
    });
  } catch (_) {
    // 인터넷이 안 되면 넣어 둔 가격으로 계산한다
  }
}
