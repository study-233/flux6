import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:fl_clash/enum/enum.dart';

const _minDesktopWidth = 640.0;
const _minFourColumnWidth = 860.0;
const _minStandardFourColumnWidth = 1040.0;
const _minStandardHeight = 824.0;
const _minStandardFourColumnHeight = 936.0;
const _mobileMaxWidth = 560.0;

int dashboardColumnsOf(double width) => width < _minFourColumnWidth ? 2 : 4;

/// The mobile cards and their editor share one centered column.
double dashboardMobileSideOf(double width) =>
    math.max(16, (width - _mobileMaxWidth) / 2);

/// [compact] shrinks type, the start button and tiles, and drops subtitles.
enum DashboardDensity {
  standard,
  compact,
  mobile;

  bool get isDesktop => this != mobile;

  bool get isCompact => this == compact;

  static DashboardDensity of(Size size) {
    if (size.width < _minDesktopWidth) {
      return mobile;
    }
    final fourColumns = dashboardColumnsOf(size.width) == 4;
    final compact = fourColumns
        ? size.width < _minStandardFourColumnWidth ||
              size.height < _minStandardFourColumnHeight
        : size.height < _minStandardHeight;
    return compact ? DashboardDensity.compact : DashboardDensity.standard;
  }
}

/// Every fixed height on the dashboard grows by [scale] so its text fits.
class DashboardDensityScope extends InheritedWidget {
  const DashboardDensityScope({
    super.key,
    this.platform,
    required this.density,
    required this.scale,
    required super.child,
  });

  final SupportPlatform? platform;
  final DashboardDensity density;
  final double scale;

  static DashboardDensityScope? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DashboardDensityScope>();

  static DashboardDensity of(BuildContext context) =>
      _of(context)?.density ?? DashboardDensity.mobile;

  static bool desktopControlsOf(BuildContext context) {
    final scope = _of(context);
    return switch (scope?.platform) {
      SupportPlatform.MacOS ||
      SupportPlatform.Windows ||
      SupportPlatform.Linux => true,
      SupportPlatform.Android => false,
      null =>
        scope?.density.isDesktop == true &&
            SupportPlatform.currentPlatform != SupportPlatform.Android,
    };
  }

  static double scaleOf(BuildContext context) => _of(context)?.scale ?? 1;

  @override
  bool updateShouldNotify(DashboardDensityScope oldWidget) =>
      platform != oldWidget.platform ||
      density != oldWidget.density ||
      scale != oldWidget.scale;
}
