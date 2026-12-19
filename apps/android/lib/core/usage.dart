import 'package:fl_clash/models/models.dart';

enum UsagePeriod { recent, day, week, month }

typedef UsageRank = ({String name, Traffic traffic});

class UsageSlice {
  const UsageSlice(this.all, this.proxy);
  final Traffic all;
  final Traffic proxy;

  factory UsageSlice.fromJson(Map<String, dynamic> json) => UsageSlice(
    Traffic.fromJson(json['All'] as Map<String, dynamic>),
    Traffic.fromJson(json['Proxy'] as Map<String, dynamic>),
  );

  num get proxied => proxy.speed.clamp(0, all.speed);
  num get direct => all.speed - proxied;
  Traffic shown(bool onlyProxy) => onlyProxy ? proxy : all;
}

class TrafficTimeline {
  const TrafficTimeline({
    required this.first,
    required this.bars,
    required this.sum,
    required this.month,
    required this.total,
    required this.earlier,
    this.ranks = const [],
    this.keep = 0,
    this.limited = false,
    this.rankError = false,
  });

  final DateTime first;
  final List<UsageSlice> bars;
  final UsageSlice sum;
  final Traffic month;
  final Traffic total;
  final bool earlier;
  final List<List<UsageRank>> ranks;
  final int keep;
  final bool limited;
  final bool rankError;

  factory TrafficTimeline.fromJson(
    Map<String, dynamic> data,
    UsagePeriod period,
  ) {
    final timeline = data['timeline'];
    if (timeline is! Map<String, dynamic>) {
      throw const FormatException('Missing traffic timeline');
    }
    final first = DateTime.parse(timeline['first'] as String);
    final bars = (timeline['bars'] as List)
        .cast<Map<String, dynamic>>()
        .map(UsageSlice.fromJson)
        .toList(growable: false);
    final count = switch (period) {
      UsagePeriod.recent || UsagePeriod.week => 7,
      UsagePeriod.day => 24,
      UsagePeriod.month => DateTime(first.year, first.month + 1, 0).day,
    };
    if (bars.length != count) {
      throw const FormatException('Unexpected traffic interval count');
    }
    return TrafficTimeline(
      first: first,
      bars: bars,
      earlier: timeline['earlier'] as bool,
      month: Traffic.fromJson(data['month'] as Map<String, dynamic>),
      total: Traffic.fromJson(data['total'] as Map<String, dynamic>),
      sum: UsageSlice.fromJson(timeline['sum'] as Map<String, dynamic>),
      keep: timeline['keep'] as int? ?? 0,
      limited: timeline['limited'] == true,
      rankError: timeline['rankError'] == true,
      ranks: [
        for (final group in timeline['ranks'] as List? ?? const [])
          [
            for (final row in (group as List).cast<Map<String, dynamic>>())
              (name: row['name'] as String, traffic: Traffic.fromJson(row)),
          ],
      ],
    );
  }
}

typedef UsageRankRange = ({
  DateTime first,
  int days,
  int group,
  bool onlyProxy,
});

class UsageRankPage {
  const UsageRankPage({
    this.rows = const [],
    this.more = false,
    this.limited = false,
    this.bars = const [],
    this.sum = const UsageSlice(Traffic(), Traffic()),
  });
  final List<UsageRank> rows;
  final bool more;
  final bool limited;
  final List<UsageSlice> bars;
  final UsageSlice sum;

  factory UsageRankPage.fromJson(Map<String, dynamic> data) => UsageRankPage(
    rows: [
      for (final row
          in (data['rows'] as List? ?? const []).cast<Map<String, dynamic>>())
        (name: row['name'] as String, traffic: Traffic.fromJson(row)),
    ],
    more: data['more'] == true,
    limited: data['limited'] == true,
    bars: [
      for (final bar
          in (data['bars'] as List? ?? const []).cast<Map<String, dynamic>>())
        UsageSlice.fromJson(bar),
    ],
    sum: UsageSlice.fromJson(data['sum'] as Map<String, dynamic>),
  );
}
