import 'package:fl_clash/common/campus_history.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

CampusUsage reading(
  DateTime time,
  num v4,
  num v6, {
  String account = 'alpha',
}) => (
  ipv4MB: v4,
  ipv6MB: v6,
  balanceFen: 97531,
  accountKey: account,
  updatedAt: time,
);

Future<CampusHistory> record(CampusUsage reading) =>
    CampusHistory.record(reading, isCurrent: () => true);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'UTC+8 sampling keeps real gaps, deduplicates days and rebases each counter',
    () async {
      final start = DateTime.utc(2026, 12, 1, 15);
      var history = await record(reading(start, 10, 120));
      expect(history.days.single.today.v4, isNull);
      history = await record(
        reading(start.add(const Duration(minutes: 10)), 22, 126),
      );
      expect(history.days.single.today, (v4: 12, v6: 6));
      history = await record(
        reading(start.add(const Duration(hours: 1)), 25, 132),
      );
      expect(history.days.last.today, (v4: null, v6: null));
      expect(history.days.last.month, (v4: 15, v6: 12));
      history = await record(
        reading(start.add(const Duration(days: 5)), 2, 140),
      );
      expect(history.days.last.month, (v4: null, v6: 20));
      expect(history.window(7).where((day) => day == null), hasLength(4));
      history = await record(
        reading(start.add(const Duration(days: 5, minutes: 1)), 3, 141),
      );
      expect(history.days.last.month, (v4: 1, v6: 21));
      history = await record(reading(DateTime.utc(2026, 12, 31, 16), 9, 333));
      expect(history.days.last.month, (v4: null, v6: null));
      expect(history.days.first.date.day, 2);
      expect(history.window(30), hasLength(30));
    },
  );

  test(
    'history excludes identifiers and balance and cannot mix accounts or stale responses',
    () async {
      final now = DateTime.utc(2026, 12, 4);
      await record(reading(now, 11, 77));
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefs.getKeys().single)!;
      expect(raw, isNot(contains('alpha')));
      expect(raw, isNot(contains('97531')));
      await CampusHistory.record(
        reading(now, 200, 210),
        isCurrent: () => false,
      );
      expect(prefs.getString(prefs.getKeys().single), raw);
      final other = await record(reading(now, 50, 100, account: 'second'));
      expect(other.days.single.month.v4, isNull);
      await prefs.setString(prefs.getKeys().single, '{');
      final repaired = await record(reading(now, 53, 102, account: 'second'));
      expect(repaired.days.single.v4, 53);
      expect(repaired.days.single.today.v4, isNull);
    },
  );

  test(
    'alerts persist, include the threshold and ignore missing balances',
    () async {
      final sample = reading(DateTime.utc(2026), 800, 500);
      expect((await CampusLimits.load()).warnUsage(sample), isFalse);
      await const CampusLimits(
        quotaMB: 1000,
        warningMB: 800,
        lowBalanceFen: 97531,
      ).save();
      final saved = await CampusLimits.load();
      expect(saved.warnUsage(sample), isTrue);
      expect(saved.overQuota(sample), isFalse);
      expect(saved.warnBalance(sample), isTrue);
      expect(
        saved.warnBalance((
          ipv4MB: 1,
          ipv6MB: 2,
          balanceFen: null,
          accountKey: null,
          updatedAt: DateTime.utc(2026),
        )),
        isFalse,
      );
      expect(saved.overQuota(reading(DateTime.utc(2026), 1000, 500)), isTrue);
      await const CampusLimits().save();
      expect((await CampusLimits.load()).warnBalance(sample), isFalse);
    },
  );
}
