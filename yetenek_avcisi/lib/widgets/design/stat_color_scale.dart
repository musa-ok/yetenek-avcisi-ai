import 'package:flutter/material.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';

/// Maps FIFA-style stat scores to semantic colors.
class StatColorScale {
  StatColorScale._();

  static Color colorFor(int? score) {
    if (score == null || score <= 0) return ScoutiqColors.textMuted;
    if (score < 50) return ScoutiqColors.statLow;
    if (score < 65) return ScoutiqColors.statMidLow;
    if (score < 75) return ScoutiqColors.statMid;
    if (score < 85) return ScoutiqColors.statHigh;
    return ScoutiqColors.statElite;
  }

  static String tierLabel(int? score) {
    if (score == null || score <= 0) return '—';
    if (score < 50) return 'Düşük';
    if (score < 65) return 'Orta';
    if (score < 75) return 'İyi';
    if (score < 85) return 'Yüksek';
    return 'Elit';
  }
}
