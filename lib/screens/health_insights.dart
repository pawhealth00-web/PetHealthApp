import 'package:cloud_firestore/cloud_firestore.dart';

/// 最近七天的健康觀察規則。
///
/// 這是專題使用的簡易風險提示，不是獸醫診斷。扣分數值集中在
/// [penaltyRules]，之後要調整規則時只需要修改這個表格。
class HealthInsights {
  static const int baseScore = 80;
  static const Map<String, int> penaltyRules = {
    // 飲食
    '嘔吐': 20,
    '拒食': 18,
    '食慾下降': 12,
    '進食量偏低': 10,
    '飲水不足': 8,
    // 更換食品是資訊，單獨出現時不扣分。

    // 行為
    '抽搐': 30,
    '活動量偏低': 10,
    '睡眠變化': 6,
    '焦慮或疲倦': 5,
    '吠叫不止': 5,
    '亂吃東西': 8,
    '攻擊性': 8,
    '躲藏': 8,

    // 排便
    '疑似血便': 25,
    '黑色糞便': 25,
    '灰白色糞便': 15,
    '糞便偏軟': 8,
    '水狀糞便': 15,
    '糞便乾硬': 6,
    '其他異常行為': 6,
  };

  static DateTime date(Map<String, dynamic> data) {
    final value = data['recordDate'] ??
        data['record_date'] ??
        data['createdAt'] ??
        data['updated_at'] ??
        data['date'];
    if (value is Timestamp) return value.toDate();
    return DateTime.tryParse(value?.toString() ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0);
  }

  static String type(Map<String, dynamic> data) {
    final raw = (data['recordType'] ?? data['type'] ?? '').toString();
    if (data.containsKey('abnormal_behaviors') || raw == '行為') {
      return 'behavior';
    }
    if (raw == '飲食') return 'diet';
    if (raw == '排便') return 'poop';
    if (raw == '疫苗') return 'vaccine';
    if (raw == 'medical' && data['type'] == '疫苗') return 'vaccine';
    if (['看診', '醫療', '驅蟲'].contains(raw)) return 'medical';
    return raw;
  }

  static List<String> warnings(Map<String, dynamic> data) {
    final found = <String>[];
    final kind = type(data);
    final note = '${data['note'] ?? ''} ${data['notes'] ?? ''}';
    final abnormal = (data['abnormal_behaviors'] as List?)
            ?.map((item) => item.toString())
            .where((item) => item != '無異常')
            .toList() ??
        <String>[];

    if (data['vomited'] == true ||
        RegExp('嘔吐|vomit', caseSensitive: false).hasMatch(note) ||
        abnormal.any((item) => item.contains('嘔吐'))) {
      found.add('嘔吐');
    }

    if (kind == 'diet') {
      final appetite = '${data['appetite'] ?? ''}';
      if (appetite.contains('不佳') || appetite.contains('下降')) {
        found.add('食慾下降');
      }
      if (data['waterStatus'] == '不足') found.add('飲水不足');
      if (data['finishedRatio'] is num &&
          (data['finishedRatio'] as num) <= 40) {
        found.add('進食量偏低');
      }
      if (data['changedFood'] == true) found.add('更換食品');
    }

    if (kind == 'poop') {
      final color = '${data['color'] ?? ''}';
      final consistency = '${data['consistency'] ?? ''}';
      if (color.contains('血') || RegExp('血便|帶血').hasMatch(note)) {
        found.add('疑似血便');
      }
      if (color.contains('黑色')) found.add('黑色糞便');
      if (color.contains('灰白')) found.add('灰白色糞便');
      if (consistency.contains('偏軟') ||
          '${data['shape'] ?? ''}'.contains('糊')) {
        found.add('糞便偏軟');
      }
      if ('${data['shape'] ?? ''}'.contains('水狀')) found.add('水狀糞便');
      if (consistency.contains('乾硬') ||
          '${data['shape'] ?? ''}'.contains('顆粒')) found.add('糞便乾硬');
    }

    if (kind == 'behavior') {
      final appetiteChange = '${data['appetite_change'] ?? ''}';
      if (appetiteChange == '拒食') {
        found.add('拒食');
      } else if (appetiteChange == '下降') {
        found.add('食慾下降');
      }
      if (data['activity_level'] is num &&
          (data['activity_level'] as num) <= 2) {
        found.add('活動量偏低');
      }
      if (data['sleep_status'] != null && data['sleep_status'] != '良好') {
        found.add('睡眠變化');
      }
      if (['焦慮', '疲倦'].contains(data['mood'])) {
        found.add('焦慮或疲倦');
      }
      for (final item in abnormal) {
        if (penaltyRules.containsKey(item) && !found.contains(item)) {
          found.add(item);
        }
        if (item == '其他' && !found.contains('其他異常行為')) {
          found.add('其他異常行為');
        }
      }
    }

    return found;
  }

  /// Highlight a record with an observed abnormality. A food change alone
  /// is informational and does not make the whole record look alarming.
  static bool needsAttention(Map<String, dynamic> data) {
    final kind = type(data);
    if (!['diet', 'poop', 'behavior'].contains(kind)) return false;
    if (warnings(data).any((warning) => warning != '更換食品')) return true;

    final note = '${data['note'] ?? ''} ${data['notes'] ?? ''}';
    if (RegExp('吐毛球|乾嘔|反胃|腹瀉|血便|拒食|精神不佳|不舒服|異常')
        .hasMatch(note)) return true;
    if (kind == 'diet') {
      return data['finishedRatio'] is num &&
          (data['finishedRatio'] as num) <= 40;
    }
    if (kind == 'poop') return data['frequency'] == '三日以上一次';
    return (data['abnormal_behaviors'] as List?)
            ?.any((value) => value.toString() != '無異常') ?? false;
  }

  static int penalty(String warning) => penaltyRules[warning] ?? 5;

  static List<Map<String, dynamic>> recent(
    Iterable<Map<String, dynamic>> records,
  ) {
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(days: 7));
    return records.where((record) {
      final when = date(record);
      return when.millisecondsSinceEpoch > 0 &&
          !when.isBefore(cutoff) &&
          !when.isAfter(now.add(const Duration(days: 1)));
    }).toList();
  }

  static DateTime _day(Map<String, dynamic> record) {
    final value = date(record);
    return DateTime(value.year, value.month, value.day);
  }

  static Set<String> _scoreWarnings(Map<String, dynamic> record) =>
      warnings(record).where((warning) => warning != '更換食品').toSet();

  static bool _observed(Map<String, dynamic> record) {
    return switch (type(record)) {
      'diet' => ('${record['foodName'] ?? record['foodType'] ?? ''}'
                  '${record['brand'] ?? ''}')
              .trim()
              .isNotEmpty ||
          record['amount'] is num,
      'poop' => record['shape'] != null &&
          record['color'] != null &&
          record['consistency'] != null,
      'behavior' => record['mood'] != null &&
          record['activity_level'] != null &&
          record['sleep_status'] != null,
      _ => false,
    };
  }

  /// Each warning is counted once at its latest occurrence in the last seven
  /// days. Two consecutive, observed symptom-free days are required before
  /// recovery starts; later clean days remove at most three points each.
  static Map<String, int> deductionBreakdown(
    Iterable<Map<String, dynamic>> records, {
    String? category,
  }) {
    final items = recent(records).where((record) {
      final recordType = type(record);
      if (category != null) return recordType == category;
      return ['diet', 'poop', 'behavior'].contains(recordType);
    }).toList();
    final lastWarning = <String, Map<String, DateTime>>{};
    final cleanDays = <String, Set<DateTime>>{};
    final warnedDays = <String, Set<DateTime>>{};
    for (final record in items) {
      final kind = type(record);
      final day = _day(record);
      final found = _scoreWarnings(record);
      if (found.isNotEmpty) {
        warnedDays.putIfAbsent(kind, () => <DateTime>{}).add(day);
        final latest = lastWarning.putIfAbsent(kind, () => <String, DateTime>{});
        for (final warning in found) {
          if (latest[warning] == null || day.isAfter(latest[warning]!)) {
            latest[warning] = day;
          }
        }
      } else if (_observed(record)) {
        cleanDays.putIfAbsent(kind, () => <DateTime>{}).add(day);
      }
    }
    final deductions = <String, int>{};
    for (final entry in lastWarning.entries) {
      final kind = entry.key;
      for (final warning in entry.value.entries) {
        var streak = 0;
        var recovered = 0;
        final today = _day({'recordDate': DateTime.now()});
        for (var day = warning.value.add(const Duration(days: 1));
            !day.isAfter(today);
            day = day.add(const Duration(days: 1))) {
          if ((warnedDays[kind]?.contains(day) ?? false) ||
              !(cleanDays[kind]?.contains(day) ?? false)) {
            streak = 0;
            continue;
          }
          streak++;
          if (streak >= 3) recovered += 3;
        }
        final remaining = penalty(warning.key) - recovered;
        if (remaining > 0) {
          deductions.update(warning.key, (value) => value + remaining,
              ifAbsent: () => remaining);
        }
      }
    }
    return deductions;
  }

  static Map<String, int> warningCounts(
    Iterable<Map<String, dynamic>> records, {
    String? category,
  }) {
    final counts = <String, int>{};
    final items = recent(records).where((record) {
      final recordType = type(record);
      if (category != null) return recordType == category;
      return ['diet', 'poop', 'behavior'].contains(recordType);
    });
    for (final record in items) {
      for (final warning in _scoreWarnings(record)) {
        counts.update(warning, (value) => value + 1, ifAbsent: () => 1);
      }
    }
    return counts;
  }

  /// One bonus per calendar day, across all categories. Three consecutive
  /// observed clean days are needed; days with a warning or no observation
  /// break the streak. No automatic six-point recovery bonus.
  static Map<String, int> bonusBreakdown(
    Iterable<Map<String, dynamic>> records, {String? category}
  ) {
    final items = recent(records).where((record) {
      final kind = type(record);
      return category == null
          ? ['diet', 'behavior', 'poop'].contains(kind)
          : kind == category;
    }).toList()..sort((a, b) => date(a).compareTo(date(b)));
    final cleanDays = <DateTime>{};
    final warningDays = <DateTime>{};
    for (final record in items) {
      final day = _day(record);
      if (_scoreWarnings(record).isNotEmpty) {
        warningDays.add(day);
      } else if (_observed(record)) {
        cleanDays.add(day);
      }
    }
    var streak = 0;
    var normalPoints = 0;
    final today = _day({'recordDate': DateTime.now()});
    for (var day = today.subtract(const Duration(days: 6));
        !day.isAfter(today);
        day = day.add(const Duration(days: 1))) {
      if (warningDays.contains(day) || !cleanDays.contains(day)) {
        streak = 0;
        continue;
      }
      streak++;
      if (streak >= 3) normalPoints += 4;
    }
    return {
      if (normalPoints > 0) '穩定紀錄': normalPoints.clamp(0, 20).toInt(),
    };
  }

  static int? score(
    Iterable<Map<String, dynamic>> records, {
    String? category,
  }) {
    final items = recent(records).where((record) {
      final recordType = type(record);
      return category == null
          ? ['diet', 'poop', 'behavior'].contains(recordType)
          : recordType == category;
    }).toList();
    if (items.isEmpty || !items.any(_observed)) return null;
    final deductions = deductionBreakdown(items, category: category)
        .values
        .fold<int>(0, (sum, points) => sum + points);
    final bonuses = bonusBreakdown(items, category: category)
        .values.fold<int>(0, (sum, points) => sum + points);
    var result = (baseScore + bonuses - deductions).clamp(0, 100).toInt();
    if (items.any((record) => _scoreWarnings(record).isNotEmpty)) {
      // A score of 85+ is labelled stable by level(); keep the label aligned
      // with a still-visible warning in the seven-day summary.
      result = result.clamp(0, 84).toInt();
    }
    final urgentCutoff = DateTime.now().subtract(const Duration(hours: 72));
    if (items.any((record) => !date(record).isBefore(urgentCutoff) &&
        _scoreWarnings(record).any((warning) =>
            ['抽搐', '疑似血便', '黑色糞便'].contains(warning)))) {
      result = result.clamp(0, 69).toInt();
    }
    return result;
  }

  static String level(int? score) {
    if (score == null) return '資料不足';
    if (score >= 85) return '狀況穩定';
    if (score >= 70) return '建議持續觀察';
    if (score >= 50) return '需要多加留意';
    return '建議諮詢獸醫';
  }

  static String summary(Iterable<Map<String, dynamic>> records) {
    final items = recent(records)
        .where((record) =>
            ['diet', 'poop', 'behavior'].contains(type(record)))
        .toList();
    if (items.isEmpty) return '最近七天沒有紀錄，健康分數暫不計算。';
    final found = items.expand(_scoreWarnings).toSet().toList();
    if (found.isEmpty) return '最近七天尚無記錄到的異常，請繼續觀察。';
    return '近期記錄：${found.take(4).join('、')}。若症狀持續或加劇，請諮詢獸醫。';
  }

  static String reminder(Map<String, dynamic> data) {
    final found = warnings(data);
    if (found.isEmpty) {
      return type(data) == 'vaccine'
          ? '請留意下次施打日期及接種後反應。'
          : '本次沒有記錄到明顯異常，請持續觀察。';
    }
    return '本次記錄：${found.join('、')}。若持續或加劇，請諮詢獸醫。';
  }
}

