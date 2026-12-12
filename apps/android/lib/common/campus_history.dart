import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CampusLimits {
  const CampusLimits({this.quotaMB, this.warningMB, this.lowBalanceFen});

  final int? quotaMB;
  final int? warningMB;
  final int? lowBalanceFen;

  static const _key = 'ustb.limits.v1';

  bool overQuota(CampusUsage usage) =>
      quotaMB != null && usage.ipv4MB >= quotaMB!;

  bool warnUsage(CampusUsage usage) =>
      overQuota(usage) || warningMB != null && usage.ipv4MB >= warningMB!;

  bool warnBalance(CampusUsage usage) =>
      lowBalanceFen != null &&
      usage.balanceFen != null &&
      usage.balanceFen! <= lowBalanceFen!;

  static Future<CampusLimits> load() async {
    final prefs = await SharedPreferences.getInstance();
    final values = prefs.getStringList(_key);
    if (values == null || values.length != 3) return const CampusLimits();
    return CampusLimits(
      quotaMB: int.tryParse(values[0]),
      warningMB: int.tryParse(values[1]),
      lowBalanceFen: int.tryParse(values[2]),
    );
  }

  Future<bool> save() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setStringList(_key, [
      for (final value in [quotaMB, warningMB, lowBalanceFen])
        value?.toString() ?? '',
    ]);
  }
}

typedef CampusChange = ({num? v4, num? v6});

class CampusDay {
  const CampusDay(this.date, this.v4, this.v6, this.today, this.month);

  final DateTime date;
  final num v4;
  final num v6;
  final CampusChange today;
  final CampusChange month;

  // Calendar dates use the portal's UTC+8 boundary even when the device travels.
  static DateTime dayOf(DateTime instant) {
    final time = instant.toUtc().add(const Duration(hours: 8));
    return DateTime.utc(time.year, time.month, time.day);
  }

  factory CampusDay.sample(CampusUsage reading, CampusDay? previous) {
    final date = dayOf(reading.updatedAt);
    final sameDay = previous?.date == date;
    final sameMonth =
        previous?.date.year == date.year && previous?.date.month == date.month;
    num? increase(num current, num? prior, num? change) {
      // A portal reset starts a fresh baseline for just that counter.
      if (prior == null || current < prior) return null;
      return (change ?? 0) + (current - prior);
    }

    CampusChange changes(bool included, CampusChange? base) => (
      v4: included ? increase(reading.ipv4MB, previous?.v4, base?.v4) : null,
      v6: included ? increase(reading.ipv6MB, previous?.v6, base?.v6) : null,
    );
    return CampusDay(
      date,
      reading.ipv4MB,
      reading.ipv6MB,
      changes(sameDay, previous?.today),
      changes(sameMonth, previous?.month),
    );
  }

  List<Object?> toJson() => [
    date.toIso8601String(),
    v4,
    v6,
    today.v4,
    today.v6,
    month.v4,
    month.v6,
  ];

  factory CampusDay.fromJson(List<dynamic> row) {
    final date = DateTime.parse(row[0] as String);
    if (row.length != 7 ||
        !date.isUtc ||
        row
            .skip(1)
            .any((n) => n != null && (n is! num || !n.isFinite || n < 0))) {
      throw const FormatException();
    }
    return CampusDay(
      date,
      row[1] as num,
      row[2] as num,
      (v4: row[3] as num?, v6: row[4] as num?),
      (v4: row[5] as num?, v6: row[6] as num?),
    );
  }
}

class CampusHistory {
  const CampusHistory(this.days);

  final List<CampusDay> days;
  static const _key = 'ustb.history.v1';

  List<CampusDay?> window(int length) {
    final byDate = {for (final sample in days) sample.date: sample};
    return List.generate(
      length,
      (i) => byDate[days.last.date.subtract(Duration(days: length - 1 - i))],
    );
  }

  static Future<CampusHistory> record(
    CampusUsage reading, {
    required bool Function() isCurrent,
  }) async {
    final account = reading.accountKey;
    if (account == null || account.isEmpty) {
      return CampusHistory([CampusDay.sample(reading, null)]);
    }
    final prefs = await SharedPreferences.getInstance();
    if (!isCurrent()) return const CampusHistory([]);
    final raw = prefs.getString(_key);
    var days = <CampusDay>[];
    String? salt;
    String scope(String salt) => Hmac(
      sha256,
      utf8.encode(salt),
    ).convert(utf8.encode(account)).toString();
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        final previousSalt = data['salt'] as String;
        if (data['scope'] == scope(previousSalt)) {
          salt = previousSalt;
          days = (data['days'] as List)
              .cast<List<dynamic>>()
              .map(CampusDay.fromJson)
              .toList();
        }
      } on Object {
        // Bad local history must not hide a fresh reading from the portal.
        days = [];
      }
    }
    final date = CampusDay.dayOf(reading.updatedAt);
    days.removeWhere(
      (day) => day.date.isAfter(date) || date.difference(day.date).inDays >= 31,
    );
    final latest = CampusDay.sample(reading, days.lastOrNull);
    if (days.lastOrNull?.date == date) days.removeLast();
    days.add(latest);
    final random = Random.secure();
    salt ??= base64Encode(List.generate(16, (_) => random.nextInt(256)));
    final saved = await prefs.setString(
      _key,
      jsonEncode({'salt': salt, 'scope': scope(salt), 'days': days}),
    );
    if (!saved) throw StateError('Campus history unavailable');
    return CampusHistory(days);
  }
}
