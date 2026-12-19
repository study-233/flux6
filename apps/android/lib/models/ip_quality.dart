import 'package:fl_clash/enum/enum.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'generated/ip_quality.freezed.dart';
part 'generated/ip_quality.g.dart';

@freezed
abstract class IpQuality with _$IpQuality {
  const factory IpQuality({
    required String ip,
    required IpQualitySource source,
    required IpType type,
    String? organization,
    int? asn,
    @Default(false) bool riskChecked,
    @Default(false) bool isProxy,
    @Default(false) bool isVpn,
    @Default(false) bool isTor,
    @Default(false) bool isAbuser,
  }) = _IpQuality;

  factory IpQuality.fromJson(Map<String, Object?> json) =>
      _$IpQualityFromJson(json);
}

extension IpQualityExt on IpQuality {
  int? get score {
    if (!riskChecked) return null;
    final penalty = switch (type) {
      IpType.residential || IpType.mobile => 0,
      IpType.business => 10,
      IpType.hosting => 25,
    };
    return (100 -
            penalty -
            (isVpn ? 15 : 0) -
            (isProxy ? 20 : 0) -
            (isTor ? 70 : 0) -
            (isAbuser ? 55 : 0))
        .clamp(0, 100);
  }

  IpQualityLevel get level {
    if (score case final value?) {
      if (value >= 80) return IpQualityLevel.good;
      return value >= 50 ? IpQualityLevel.normal : IpQualityLevel.risky;
    }
    if (isTor || isAbuser) {
      return IpQualityLevel.risky;
    }
    return switch (type) {
      IpType.residential ||
      IpType.mobile ||
      IpType.business => IpQualityLevel.good,
      IpType.hosting => IpQualityLevel.normal,
    };
  }
}
