import 'package:flutter_test/flutter_test.dart';
import 'package:pet_health_app/screens/health_insights.dart';

void main() {
  Map<String, dynamic> diet(DateTime day, {bool vomited = false}) => {
        'recordType': '飲食',
        'recordDate': day.toIso8601String(),
        'foodName': '飼料',
        'amount': 40,
        'vomited': vomited,
      };

  test('異常後兩個正常日仍保留扣分，第三日才緩慢恢復', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final warning = diet(today.subtract(const Duration(days: 3)), vomited: true);
    final firstClean = diet(today.subtract(const Duration(days: 2)));
    final secondClean = diet(today.subtract(const Duration(days: 1)));
    final thirdClean = diet(today);
    expect(HealthInsights.deductionBreakdown([warning])['嘔吐'], 20);
    expect(HealthInsights.deductionBreakdown([warning, firstClean])['嘔吐'], 20);
    expect(HealthInsights.deductionBreakdown([warning, firstClean, secondClean])['嘔吐'], 20);
    expect(HealthInsights.deductionBreakdown([warning, firstClean, secondClean, thirdClean])['嘔吐'], 17);
    expect(HealthInsights.score([warning, firstClean, secondClean, thirdClean]), lessThanOrEqualTo(84));
    expect(HealthInsights.warningCounts([warning, firstClean, secondClean])['嘔吐'], 1);
  });

  test('同一天多筆紀錄不會誤算成多天恢復', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final warning = diet(today.subtract(const Duration(days: 3)), vomited: true);
    final clean = diet(today.subtract(const Duration(days: 2)));
    expect(HealthInsights.deductionBreakdown([warning, clean, clean])['嘔吐'], 20);
    final sameDayWarning = diet(today.subtract(const Duration(days: 2)), vomited: true);
    expect(HealthInsights.deductionBreakdown(
        [warning, clean, sameDayWarning])['嘔吐'], 20);
  });

  test('七天完整正常紀錄才可到 100 分，缺天不加分', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final sevenDays = List.generate(7, (index) =>
        diet(today.subtract(Duration(days: 6 - index))));
    expect(HealthInsights.score(sevenDays), 100);
    expect(HealthInsights.score([sevenDays.first]), 80);
    expect(HealthInsights.score([]), isNull);
  });
}
