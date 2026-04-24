import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../utils/theme.dart';

// ── Brand colours (from spec) ────────────────────────────────────────────────
const _kPending = Color(0xFFF57F17);
const _kActive = Color(0xFF1565C0);
const _kResolved = Color(0xFF2E7D32);
const _kEscalated = Color(0xFFD84315);
const _kBar = Color(0xFF1B5E20);

// ── District → Province lookup ───────────────────────────────────────────────
const _kDistrictToProvince = <String, String>{
  'Gasabo': 'Kigali City', 'Kicukiro': 'Kigali City', 'Nyarugenge': 'Kigali City',
  'Bugesera': 'Eastern', 'Gatsibo': 'Eastern', 'Kayonza': 'Eastern',
  'Kirehe': 'Eastern', 'Ngoma': 'Eastern', 'Nyagatare': 'Eastern', 'Rwamagana': 'Eastern',
  'Burera': 'Northern', 'Gakenke': 'Northern', 'Gicumbi': 'Northern',
  'Musanze': 'Northern', 'Rulindo': 'Northern',
  'Gisagara': 'Southern', 'Huye': 'Southern', 'Kamonyi': 'Southern',
  'Muhanga': 'Southern', 'Nyamagabe': 'Southern', 'Nyanza': 'Southern',
  'Nyaruguru': 'Southern', 'Ruhango': 'Southern',
  'Karongi': 'Western', 'Ngororero': 'Western', 'Nyabihu': 'Western',
  'Nyamasheke': 'Western', 'Rubavu': 'Western', 'Rusizi': 'Western', 'Rutsiro': 'Western',
};

const _kProvinces = ['Kigali City', 'Northern', 'Southern', 'Eastern', 'Western'];
const _kProvinceShort = ['Kigali', 'North', 'South', 'East', 'West'];

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Analytics')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('reports').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];
          final reports =
              docs.map((d) => d.data() as Map<String, dynamic>).toList();

          // ── Status breakdown ─────────────────────────────────────────────
          final pending =
              reports.where((r) => r['status'] == 'pending').length;
          final active =
              reports.where((r) => r['status'] == 'in-progress').length;
          final resolved =
              reports.where((r) => r['status'] == 'resolved').length;
          final escalated =
              reports.where((r) => r['status'] == 'escalated').length;
          final total = reports.length;

          // ── Province counts ──────────────────────────────────────────────
          final provCounts = <String, int>{for (final p in _kProvinces) p: 0};
          for (final r in reports) {
            final district =
                ((r['location'] as Map?)?['district'] as String?) ?? '';
            final prov = _kDistrictToProvince[district];
            if (prov != null) provCounts[prov] = (provCounts[prov] ?? 0) + 1;
          }

          // ── Monthly counts (last 6 months) ───────────────────────────────
          final now = DateTime.now();
          final monthCounts = List<int>.filled(6, 0);
          final monthLabels = <String>[];
          for (int i = 5; i >= 0; i--) {
            monthLabels
                .add(DateFormat('MMM').format(DateTime(now.year, now.month - i)));
          }
          for (final r in reports) {
            final ts = r['createdAt'];
            if (ts is Timestamp) {
              final date = ts.toDate();
              for (int i = 0; i < 6; i++) {
                final target =
                    DateTime(now.year, now.month - (5 - i));
                if (date.year == target.year && date.month == target.month) {
                  monthCounts[i]++;
                }
              }
            }
          }

          // ── Avg resolution time ──────────────────────────────────────────
          double totalDays = 0;
          int resolvedWithTs = 0;
          for (final r in reports) {
            if (r['status'] == 'resolved' &&
                r['resolvedAt'] is Timestamp &&
                r['createdAt'] is Timestamp) {
              final created = (r['createdAt'] as Timestamp).toDate();
              final resolvedAt = (r['resolvedAt'] as Timestamp).toDate();
              totalDays += resolvedAt.difference(created).inHours / 24.0;
              resolvedWithTs++;
            }
          }
          final avgDays =
              resolvedWithTs > 0 ? totalDays / resolvedWithTs : 0.0;

          // ── Escalation rate ──────────────────────────────────────────────
          final escalationRate =
              total > 0 ? escalated / total * 100 : 0.0;

          // ── Top district ─────────────────────────────────────────────────
          final districtCounts = <String, int>{};
          for (final r in reports) {
            final d =
                ((r['location'] as Map?)?['district'] as String?) ?? '';
            if (d.isNotEmpty) {
              districtCounts[d] = (districtCounts[d] ?? 0) + 1;
            }
          }
          final topDistrict = districtCounts.isEmpty
              ? '—'
              : districtCounts.entries
                  .reduce((a, b) => a.value > b.value ? a : b)
                  .key;

          // ── Top category ─────────────────────────────────────────────────
          final catCounts = <String, int>{};
          for (final r in reports) {
            final c = (r['category'] as String?) ?? '';
            if (c.isNotEmpty) catCounts[c] = (catCounts[c] ?? 0) + 1;
          }
          final topCategory = catCounts.isEmpty
              ? '—'
              : catCounts.entries
                  .reduce((a, b) => a.value > b.value ? a : b)
                  .key;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionTitle('Report Status Breakdown'),
                _DonutCard(
                  pending: pending,
                  active: active,
                  resolved: resolved,
                  escalated: escalated,
                  total: total,
                ),
                const SizedBox(height: 20),
                const _SectionTitle('Reports by Province'),
                _BarCard(
                  provinceShortNames: _kProvinceShort,
                  counts: _kProvinces
                      .map((p) => provCounts[p] ?? 0)
                      .toList(),
                ),
                const SizedBox(height: 20),
                const _SectionTitle('Monthly Submission Trend'),
                _LineCard(
                  monthCounts: monthCounts,
                  monthLabels: monthLabels,
                ),
                const SizedBox(height: 20),
                const _SectionTitle('Key Metrics'),
                _MetricsGrid(
                  avgDays: avgDays,
                  escalationRate: escalationRate,
                  topDistrict: topDistrict,
                  topCategory: topCategory,
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ── Section title ─────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      );
}

// ── Shared card wrapper ───────────────────────────────────────────────────────

class _ChartCard extends StatelessWidget {
  final Widget child;
  const _ChartCard({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      );
}

// ── 1. Donut Chart ─────────────────────────────────────────────────────────────

class _DonutCard extends StatefulWidget {
  final int pending, active, resolved, escalated, total;
  const _DonutCard({
    required this.pending,
    required this.active,
    required this.resolved,
    required this.escalated,
    required this.total,
  });

  @override
  State<_DonutCard> createState() => _DonutCardState();
}

class _DonutCardState extends State<_DonutCard> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final sections = [
      _Slice('Pending', widget.pending, _kPending, 0),
      _Slice('Active', widget.active, _kActive, 1),
      _Slice('Resolved', widget.resolved, _kResolved, 2),
      _Slice('Escalated', widget.escalated, _kEscalated, 3),
    ];

    return _ChartCard(
      child: Row(
        children: [
          SizedBox(
            width: 150,
            height: 150,
            child: PieChart(
              PieChartData(
                sections: widget.total == 0
                    ? [
                        PieChartSectionData(
                          value: 1,
                          color: AppColors.border,
                          title: '',
                          radius: 30,
                        )
                      ]
                    : sections.map((s) {
                        final touched = _touchedIndex == s.index;
                        return PieChartSectionData(
                          value: s.count.toDouble(),
                          color: s.color,
                          title: '',
                          radius: touched ? 38 : 28,
                        );
                      }).toList(),
                centerSpaceRadius: 44,
                sectionsSpace: 3,
                pieTouchData: PieTouchData(
                  touchCallback: (event, response) {
                    setState(() {
                      if (!event.isInterestedForInteractions ||
                          response == null ||
                          response.touchedSection == null) {
                        _touchedIndex = -1;
                      } else {
                        _touchedIndex =
                            response.touchedSection!.touchedSectionIndex;
                      }
                    });
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: sections.map((s) {
                final pct = widget.total > 0
                    ? (s.count / widget.total * 100).toStringAsFixed(1)
                    : '0.0';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: s.color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.label,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ),
                      Text(
                        '${s.count}',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: s.color),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '($pct%)',
                        style: const TextStyle(
                            fontSize: 10, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _Slice {
  final String label;
  final int count;
  final Color color;
  final int index;
  const _Slice(this.label, this.count, this.color, this.index);
}

// ── 2. Province Bar Chart ─────────────────────────────────────────────────────

class _BarCard extends StatelessWidget {
  final List<String> provinceShortNames;
  final List<int> counts;

  const _BarCard({
    required this.provinceShortNames,
    required this.counts,
  });

  @override
  Widget build(BuildContext context) {
    final maxCount =
        counts.isEmpty ? 1 : counts.reduce((a, b) => a > b ? a : b);
    final maxY = maxCount == 0 ? 5.0 : maxCount * 1.3;

    return _ChartCard(
      child: SizedBox(
        height: 190,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) =>
                  const FlLine(color: AppColors.border, strokeWidth: 0.8),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  getTitlesWidget: (v, _) => Text(
                    v.toInt().toString(),
                    style: const TextStyle(
                        fontSize: 10, color: AppColors.textMuted),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (value, _) {
                    final idx = value.toInt();
                    if (idx < 0 || idx >= provinceShortNames.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        provinceShortNames[idx],
                        style: const TextStyle(
                            fontSize: 9, color: AppColors.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: List.generate(
              provinceShortNames.length,
              (i) => BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: counts[i].toDouble(),
                    color: _kBar,
                    width: 24,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(5)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── 3. Monthly Line Chart ─────────────────────────────────────────────────────

class _LineCard extends StatelessWidget {
  final List<int> monthCounts;
  final List<String> monthLabels;

  const _LineCard({
    required this.monthCounts,
    required this.monthLabels,
  });

  @override
  Widget build(BuildContext context) {
    final maxCount =
        monthCounts.isEmpty ? 1 : monthCounts.reduce((a, b) => a > b ? a : b);
    final maxY = maxCount == 0 ? 5.0 : maxCount * 1.35;

    final spots = List.generate(
      monthCounts.length,
      (i) => FlSpot(i.toDouble(), monthCounts[i].toDouble()),
    );

    return _ChartCard(
      child: SizedBox(
        height: 160,
        child: LineChart(
          LineChartData(
            minX: 0,
            maxX: (monthCounts.length - 1).toDouble(),
            minY: 0,
            maxY: maxY,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) =>
                  const FlLine(color: AppColors.border, strokeWidth: 0.8),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  getTitlesWidget: (v, _) => Text(
                    v.toInt().toString(),
                    style: const TextStyle(
                        fontSize: 10, color: AppColors.textMuted),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  getTitlesWidget: (value, _) {
                    final idx = value.toInt();
                    if (idx < 0 || idx >= monthLabels.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        monthLabels[idx],
                        style: const TextStyle(
                            fontSize: 10, color: AppColors.textSecondary),
                      ),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: _kActive,
                barWidth: 2.5,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (spot, pct, bar, idx) => FlDotCirclePainter(
                    radius: 3.5,
                    color: _kActive,
                    strokeColor: Colors.white,
                    strokeWidth: 1.5,
                  ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  color: _kActive.withValues(alpha: 0.08),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── 4. Key Metrics Grid ───────────────────────────────────────────────────────

class _MetricsGrid extends StatelessWidget {
  final double avgDays;
  final double escalationRate;
  final String topDistrict;
  final String topCategory;

  const _MetricsGrid({
    required this.avgDays,
    required this.escalationRate,
    required this.topDistrict,
    required this.topCategory,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: Icons.timer_outlined,
                color: _kActive,
                label: 'Avg Resolution',
                value: avgDays == 0
                    ? '—'
                    : '${avgDays.toStringAsFixed(1)} days',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                icon: Icons.trending_up_rounded,
                color: _kEscalated,
                label: 'Escalation Rate',
                value: '${escalationRate.toStringAsFixed(1)}%',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                icon: Icons.location_on_outlined,
                color: _kResolved,
                label: 'Top District',
                value: topDistrict,
                compact: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                icon: Icons.category_outlined,
                color: _kPending,
                label: 'Top Category',
                value: topCategory,
                compact: true,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final bool compact;

  const _MetricCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: compact ? 14 : 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
                fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
