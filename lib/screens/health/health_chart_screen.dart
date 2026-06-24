// lib/screens/health/health_chart_screen.dart
// 健康趋势图表 - 某成员的身高/体重历史折线图

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../models/models.dart';

class HealthChartScreen extends StatefulWidget {
  final Member member;
  const HealthChartScreen({super.key, required this.member});

  @override
  State<HealthChartScreen> createState() => _HealthChartScreenState();
}

class _HealthChartScreenState extends State<HealthChartScreen> {
  final _db = DatabaseHelper();
  List<HealthRecord> _records = [];
  bool _showWeight = true; // true=体重, false=身高

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await _db.getHealthRecords(widget.member.id!);
    // 图表需要按时间正序
    records.sort((a, b) => a.recordDate.compareTo(b.recordDate));
    if (mounted) setState(() => _records = records);
  }

  List<HealthRecord> get _validRecords => _records.where((r) {
        return _showWeight ? r.weight != null : r.height != null;
      }).toList();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = const Color(0xFF534AB7);

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.member.name} 的健康趋势'),
      ),
      body: Column(
        children: [
          // 切换体重/身高
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true,  label: Text('体重'), icon: Icon(Icons.monitor_weight_outlined)),
                ButtonSegment(value: false, label: Text('身高'), icon: Icon(Icons.height_outlined)),
              ],
              selected: {_showWeight},
              onSelectionChanged: (s) => setState(() => _showWeight = s.first),
            ),
          ),

          // 图表
          Expanded(
            child: _validRecords.length < 2
                ? Center(
                    child: Text(
                      '至少需要2条记录才能显示趋势图\n请在健康记录页面添加更多数据',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        height: 1.6,
                      ),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 24, 24),
                    child: LineChart(
                      LineChartData(
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: _calcInterval(),
                          getDrawingHorizontalLine: (value) => FlLine(
                            color: isDark
                                ? Colors.white.withOpacity(0.08)
                                : Colors.black.withOpacity(0.06),
                            strokeWidth: 1,
                          ),
                        ),
                        titlesData: FlTitlesData(
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 48,
                              interval: _calcInterval(),
                              getTitlesWidget: (value, meta) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Text(
                                  value.toStringAsFixed(1),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withOpacity(0.5),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 32,
                              interval: _calcDateInterval(),
                              getTitlesWidget: (value, meta) {
                                final date = DateTime.fromMillisecondsSinceEpoch(
                                    value.toInt());
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    DateFormat('M/d').format(date),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withOpacity(0.5),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                        ),
                        borderData: FlBorderData(show: false),
                        minY: _minY(),
                        maxY: _maxY(),
                        lineBarsData: [
                          LineChartBarData(
                            spots: _validRecords.map((r) {
                              final x = r.recordDate.millisecondsSinceEpoch.toDouble();
                              final y = _showWeight ? r.weight! : r.height!;
                              return FlSpot(x, y);
                            }).toList(),
                            isCurved: true,
                            curveSmoothness: 0.3,
                            color: accentColor,
                            barWidth: 2.5,
                            isStrokeCapRound: true,
                            dotData: FlDotData(
                              show: true,
                              getDotPainter: (spot, percent, bar, index) =>
                                  FlDotCirclePainter(
                                radius: 4,
                                color: Colors.white,
                                strokeColor: accentColor,
                                strokeWidth: 2,
                              ),
                            ),
                            belowBarData: BarAreaData(
                              show: true,
                              color: accentColor.withOpacity(0.08),
                            ),
                          ),
                        ],
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipItems: (spots) => spots.map((s) {
                              final date = DateTime.fromMillisecondsSinceEpoch(
                                  s.x.toInt());
                              return LineTooltipItem(
                                '${DateFormat('yyyy/M/d').format(date)}\n'
                                '${s.y.toStringAsFixed(1)} ${_showWeight ? "kg" : "cm"}',
                                const TextStyle(
                                    color: Colors.white, fontSize: 12),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),

          // 统计摘要
          if (_validRecords.length >= 2) _buildSummary(),
        ],
      ),
    );
  }

  Widget _buildSummary() {
    final values = _validRecords
        .map((r) => _showWeight ? r.weight! : r.height!)
        .toList();
    final first  = values.first;
    final latest = values.last;
    final diff   = latest - first;
    final unit   = _showWeight ? 'kg' : 'cm';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _summaryItem('最早', '${first.toStringAsFixed(1)} $unit'),
          _summaryItem('最新', '${latest.toStringAsFixed(1)} $unit'),
          _summaryItem(
            '变化',
            '${diff >= 0 ? "+" : ""}${diff.toStringAsFixed(1)} $unit',
            color: _showWeight
                ? (diff > 0 ? Colors.red : Colors.green)
                : (diff > 0 ? Colors.green : Colors.orange),
          ),
          _summaryItem('记录数', '${_validRecords.length} 条'),
        ],
      ),
    );
  }

  Widget _summaryItem(String label, String value, {Color? color}) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }

  double _minY() {
    final vals = _validRecords.map((r) => _showWeight ? r.weight! : r.height!);
    return (vals.reduce((a, b) => a < b ? a : b) - (_showWeight ? 3 : 2));
  }

  double _maxY() {
    final vals = _validRecords.map((r) => _showWeight ? r.weight! : r.height!);
    return (vals.reduce((a, b) => a > b ? a : b) + (_showWeight ? 3 : 2));
  }

  double _calcInterval() => _showWeight ? 5 : 2;

  double _calcDateInterval() {
    if (_validRecords.length < 2) return 1;
    final span = _validRecords.last.recordDate
        .difference(_validRecords.first.recordDate)
        .inMilliseconds
        .toDouble();
    return span / 4;
  }
}
