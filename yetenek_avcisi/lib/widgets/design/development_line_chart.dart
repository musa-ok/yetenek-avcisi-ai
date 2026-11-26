import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:yetenek_avcisi/core/theme/scoutiq_theme.dart';
import 'package:yetenek_avcisi/widgets/design/stat_color_scale.dart';

import 'package:yetenek_avcisi/core/utils/fifa_six_stats.dart' show StatHistoryPoint;
import 'package:yetenek_avcisi/widgets/design/scoutiq_card.dart';

class DevelopmentLineChart extends StatefulWidget {
  const DevelopmentLineChart({
    super.key,
    required this.seriesByStat,
    this.initialStatKey = 'ovr',
    this.height = 220,
  });

  final Map<String, List<StatHistoryPoint>> seriesByStat;
  final String initialStatKey;
  final double height;

  @override
  State<DevelopmentLineChart> createState() => _DevelopmentLineChartState();
}

class _DevelopmentLineChartState extends State<DevelopmentLineChart> {
  late String _selectedKey;

  static const _statLabels = <String, String>{
    'ovr': 'OVR',
    'pace': 'Hız',
    'finishing': 'Şut',
    'passing': 'Pas',
    'dribbling': 'Dripling',
    'defending': 'Defans',
    'strength': 'Fizik',
  };

  @override
  void initState() {
    super.initState();
    _selectedKey = widget.seriesByStat.containsKey(widget.initialStatKey)
        ? widget.initialStatKey
        : (widget.seriesByStat.keys.isNotEmpty
            ? widget.seriesByStat.keys.first
            : 'ovr');
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.seriesByStat[_selectedKey] ?? [];
    final color = StatColorScale.colorFor(
      points.isNotEmpty ? points.last.value : null,
    );

    return ScoutiqCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Gelişim eğrisi',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ScoutiqColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: widget.seriesByStat.keys.map((key) {
                final selected = key == _selectedKey;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(_statLabels[key] ?? key),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedKey = key),
                    selectedColor: ScoutiqColors.primary.withValues(alpha: 0.2),
                    backgroundColor: ScoutiqColors.surfaceLight,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? ScoutiqColors.primary
                          : ScoutiqColors.textSecondary,
                    ),
                    side: BorderSide(
                      color: selected
                          ? ScoutiqColors.primary.withValues(alpha: 0.5)
                          : ScoutiqColors.border,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          if (points.length < 2)
            SizedBox(
              height: widget.height,
              child: Center(
                child: Text(
                  'Birden fazla analiz sonrası trend görünür.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: ScoutiqColors.textMuted,
                    fontSize: 13,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: widget.height,
              child: LineChart(
                LineChartData(
                  minY: 0,
                  maxY: 99,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: ScoutiqColors.border,
                      strokeWidth: 1,
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (v, _) => Text(
                          v.toInt().toString(),
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: ScoutiqColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: 1,
                        getTitlesWidget: (v, meta) {
                          final i = v.toInt();
                          if (i < 0 || i >= points.length) {
                            return const SizedBox.shrink();
                          }
                          final d = points[i].date;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '${d.day}.${d.month}',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                color: ScoutiqColors.textMuted,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      spots: [
                        for (var i = 0; i < points.length; i++)
                          FlSpot(i.toDouble(), points[i].value.toDouble()),
                      ],
                      isCurved: true,
                      color: color,
                      barWidth: 3,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                          radius: 4,
                          color: color,
                          strokeWidth: 2,
                          strokeColor: ScoutiqColors.background,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: color.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
