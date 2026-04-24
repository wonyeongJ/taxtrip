import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:taxtrip_app/features/exchange/models/exchange_rate.dart';
import 'package:taxtrip_app/features/exchange/models/exchange_record.dart';
import 'package:taxtrip_app/features/purchases/models/purchase_record.dart';
import 'package:taxtrip_app/features/trips/models/travel_trip.dart';

class TripAnalysisDashboard extends StatefulWidget {
  const TripAnalysisDashboard({
    required this.data,
    required this.krwForPurchase,
    this.latestRates,
    super.key,
  });

  final CalendarData data;
  final double? Function(PurchaseRecord) krwForPurchase;
  final Map<String, ExchangeRateSnapshot>? latestRates;

  @override
  State<TripAnalysisDashboard> createState() => TripAnalysisDashboardState();
}

class TripAnalysisDashboardState extends State<TripAnalysisDashboard> {
  String? _selectedTripId;
  TripMetrics? _cachedMetrics;
  String? _cachedTripId;
  List<TravelTrip>? _sortedTrips;

  static const List<Color> _chartPalette = [
    Color(0xFFFF6B6B),
    Color(0xFFFFA94D),
    Color(0xFFFFD43B),
    Color(0xFF69DB7C),
    Color(0xFF4DABF7),
    Color(0xFF748FFC),
    Color(0xFFF783AC),
    Color(0xFF63E6BE),
  ];

  static const List<Color> _lineGradient = [
    Color(0xFFFF6B6B),
    Color(0xFFFF922B),
  ];

  @override
  void initState() {
    super.initState();
    _sortedTrips = [...widget.data.trips]..sort((a, b) {
      final byEnd = b.endDate.compareTo(a.endDate);
      if (byEnd != 0) return byEnd;
      return b.startDate.compareTo(a.startDate);
    });
    if (_sortedTrips!.isNotEmpty) {
      _selectedTripId = _sortedTrips!.first.id;
    }
  }

  void _updateMetrics(
    String tripId,
    List<PurchaseRecord> purchases,
    List<ExchangeRecord> exchanges,
  ) {
    if (_cachedTripId == tripId && _cachedMetrics != null) {
      return;
    }
    final trip = widget.data.trips.firstWhere((t) => t.id == tripId);
    _cachedMetrics = _buildMetrics(
      trip: trip,
      purchases: purchases,
      exchanges: exchanges,
    );
    _cachedTripId = tripId;
  }

  @override
  Widget build(BuildContext context) {
    final sortedTrips = _sortedTrips!;

    if (sortedTrips.isEmpty) {
      return const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('분석할 여행 데이터가 없습니다.'),
        ),
      );
    }

    final selectedTrip = sortedTrips.firstWhere(
      (t) => t.id == _selectedTripId,
      orElse: () => sortedTrips.first,
    );

    final tripPurchases =
        widget.data.purchases
            .where((p) => p.tripId == selectedTrip.id)
            .toList();
    final tripExchanges =
        widget.data.exchanges
            .where((e) => e.tripId == selectedTrip.id)
            .toList();

    _updateMetrics(selectedTrip.id, tripPurchases, tripExchanges);
    final metrics = _cachedMetrics!;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '여행 분석 대시보드',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              '최신 여행이 기본으로 선택돼요. 필요하면 여행을 바꿔서 확인하세요.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.black54),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _selectedTripId,
              decoration: const InputDecoration(
                labelText: '분석 여행 선택',
                border: OutlineInputBorder(),
              ),
              items:
                  sortedTrips
                      .map(
                        (t) => DropdownMenuItem<String>(
                          value: t.id,
                          child: Text(
                            '${t.name} (${DateFormat('yyyy.MM.dd').format(t.startDate)} - ${DateFormat('yyyy.MM.dd').format(t.endDate)})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() => _selectedTripId = v);
              },
            ),
            const SizedBox(height: 14),
            _buildTripDashboard(context, selectedTrip, metrics),
          ],
        ),
      ),
    );
  }

  TripMetrics _buildMetrics({
    required TravelTrip trip,
    required List<PurchaseRecord> purchases,
    required List<ExchangeRecord> exchanges,
  }) {
    final categoryKrw = <String, double>{};
    final categoryForeignByCategory = <String, Map<String, double>>{};
    final exchangedForeign = <String, double>{};
    final spentForeign = <String, double>{};
    final taxFreeSavingsForeign = <String, double>{};
    final exchangeComparisons = <ExchangeComparison>[];
    final dailyKrw = <DateTime, double>{};
    final dailyForeign = <DateTime, Map<String, double>>{};
    final totalExchangedKrw = exchanges.fold<double>(
      0,
      (acc, e) => acc + e.krwAmount,
    );

    final totalKrw = purchases.fold<double>(0, (acc, p) {
      final krw = widget.krwForPurchase(p) ?? 0;
      if (krw > 0) {
        final category = p.category.trim().isEmpty ? '기타' : p.category.trim();
        categoryKrw[category] = (categoryKrw[category] ?? 0) + krw;
        final currency = p.localCurrency.toUpperCase();
        final categoryForeign = categoryForeignByCategory.putIfAbsent(
          category,
          () => <String, double>{},
        );
        categoryForeign[currency] =
            (categoryForeign[currency] ?? 0) + p.localAmount;

        final rawDate = p.purchaseDate ?? trip.startDate;
        final date = DateTime(rawDate.year, rawDate.month, rawDate.day);
        dailyKrw[date] = (dailyKrw[date] ?? 0) + krw;
        final dailyForeignMap = dailyForeign.putIfAbsent(
          date,
          () => <String, double>{},
        );
        dailyForeignMap[currency] =
            (dailyForeignMap[currency] ?? 0) + p.localAmount;
      }
      return acc + krw;
    });

    for (final e in exchanges) {
      exchangedForeign[e.foreignCurrency] =
          (exchangedForeign[e.foreignCurrency] ?? 0) + e.foreignAmount;
    }
    for (final p in purchases) {
      final currency = p.localCurrency.toUpperCase();
      spentForeign[currency] = (spentForeign[currency] ?? 0) + p.localAmount;
    }

    double remainKrwEstimate = 0;
    final remainByCurrency = <String, double>{};
    for (final entry in exchangedForeign.entries) {
      final currency = entry.key.toUpperCase();
      final remain = entry.value - (spentForeign[currency] ?? 0);
      remainByCurrency[currency] = remain;
      final nowRate = widget.data.latestRates[currency]?.rate;
      if (nowRate != null) {
        remainKrwEstimate += remain * nowRate;
      }

      final exForCurrency =
          exchanges
              .where((x) => x.foreignCurrency.toUpperCase() == currency)
              .toList();
      final sumKrw = exForCurrency.fold<double>(0, (a, b) => a + b.krwAmount);
      final sumForeign = exForCurrency.fold<double>(
        0,
        (a, b) => a + b.foreignAmount,
      );
      final avgRate = sumForeign > 0 ? sumKrw / sumForeign : null;
      if (avgRate == null) continue;

      final nowRateRaw = widget.data.latestRates[currency]?.rate;
      if (nowRateRaw == null) continue;
      final unit = _currencyUnits[currency] ?? 1;
      final avgDisplay = avgRate * unit;
      final nowDisplay = nowRateRaw * unit;
      final pct =
          avgDisplay == 0
              ? 0.0
              : ((nowDisplay - avgDisplay) / avgDisplay) * 100;

      exchangeComparisons.add(
        ExchangeComparison(
          currency: currency,
          avgRateDisplay: avgDisplay,
          nowRateDisplay: nowDisplay,
          diffPct: pct,
        ),
      );
    }

    final int days = trip.endDate.difference(trip.startDate).inDays.abs() + 1;
    final dailyAverageKrw = days > 0 ? totalKrw / days : totalKrw;
    final dailyAverageForeign = <String, double>{};
    for (final entry in spentForeign.entries) {
      dailyAverageForeign[entry.key] =
          days > 0 ? entry.value / days : entry.value;
    }

    double taxFreeSavingsKrw = 0;
    for (final p in purchases.where((x) => x.isTaxFree)) {
      final krw = widget.krwForPurchase(p);
      if (krw == null || p.localAmount <= 0) continue;
      final effectiveRate = krw / p.localAmount;
      final refundedLocal =
          (p.taxFreeAmount != null && p.taxFreeAmount! > 0)
              ? p.taxFreeAmount!
              : (p.localAmount * 0.08);
      taxFreeSavingsKrw += refundedLocal * effectiveRate;
      final currency = p.localCurrency.toUpperCase();
      taxFreeSavingsForeign[currency] =
          (taxFreeSavingsForeign[currency] ?? 0) + refundedLocal;
    }

    final startDay = DateTime(
      trip.startDate.year,
      trip.startDate.month,
      trip.startDate.day,
    );
    final endDay = DateTime(
      trip.endDate.year,
      trip.endDate.month,
      trip.endDate.day,
    );
    final moneyFx = NumberFormat('#,##0.00', 'en_US');
    final linePoints = <DailyPoint>[];
    DateTime cursor = startDay;
    int index = 0;
    while (!cursor.isAfter(endDay)) {
      final foreignSummary = _formatForeignAmounts(
        dailyForeign[cursor] ?? const <String, double>{},
        moneyFx,
      );
      linePoints.add(
        DailyPoint(
          index.toDouble(),
          dailyKrw[cursor] ?? 0,
          DateFormat('MM/dd').format(cursor),
          foreignSummary,
        ),
      );
      cursor = cursor.add(const Duration(days: 1));
      index++;
    }

    return TripMetrics(
      totalKrw: totalKrw,
      totalExchangedKrw: totalExchangedKrw,
      dailyAverageKrw: dailyAverageKrw,
      taxFreeSavingsKrw: taxFreeSavingsKrw,
      categoryKrw: categoryKrw,
      categoryForeignByCategory: categoryForeignByCategory,
      linePoints: linePoints,
      exchangedByCurrency: exchangedForeign,
      spentByCurrency: spentForeign,
      dailyAverageByCurrency: dailyAverageForeign,
      taxFreeSavingsByCurrency: taxFreeSavingsForeign,
      remainByCurrency: remainByCurrency,
      remainKrwEstimate: remainKrwEstimate,
      exchangeComparisons: exchangeComparisons,
    );
  }

  Widget _buildTripDashboard(
    BuildContext context,
    TravelTrip trip,
    TripMetrics metrics,
  ) {
    final moneyKrw = NumberFormat('#,##0', 'ko_KR');
    final moneyFx = NumberFormat('#,##0.00', 'en_US');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip.name,
                  style: GoogleFonts.notoSansKr(
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                    color: const Color(0xFF1F2937),
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${DateFormat('yyyy.MM.dd').format(trip.startDate)} - ${DateFormat('yyyy.MM.dd').format(trip.endDate)}',
                  style: GoogleFonts.notoSansKr(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.0,
              children: [
                _kpiCard(
                  context,
                  title: '총 환전액',
                  value: '${moneyKrw.format(metrics.totalExchangedKrw)} KRW',
                  secondaryValue: _formatForeignAmounts(
                    metrics.exchangedByCurrency,
                    moneyFx,
                  ),
                  icon: Icons.currency_exchange_rounded,
                  colors: const [Color(0xFF6366F1), Color(0xFF4F46E5)],
                ),
                _kpiCard(
                  context,
                  title: '총 지출액',
                  value: '${moneyKrw.format(metrics.totalKrw)} KRW',
                  secondaryValue: _formatForeignAmounts(
                    metrics.spentByCurrency,
                    moneyFx,
                  ),
                  icon: Icons.account_balance_wallet_rounded,
                  colors: const [Color(0xFFFB7185), Color(0xFFE11D48)],
                ),
                _kpiCard(
                  context,
                  title: '남은 잔액',
                  value: '${moneyKrw.format(metrics.remainKrwEstimate)} KRW',
                  secondaryValue: _formatForeignAmounts(
                    metrics.remainByCurrency,
                    moneyFx,
                  ),
                  icon: Icons.payments_rounded,
                  colors: const [Color(0xFFFBBF24), Color(0xFFF59E0B)],
                ),
                _kpiCard(
                  context,
                  title: '일평균 지출액',
                  value: '${moneyKrw.format(metrics.dailyAverageKrw)} KRW',
                  secondaryValue: _formatForeignAmounts(
                    metrics.dailyAverageByCurrency,
                    moneyFx,
                  ),
                  icon: Icons.calendar_view_week_rounded,
                  colors: const [Color(0xFF60A5FA), Color(0xFF2563EB)],
                ),
                _kpiCard(
                  context,
                  title: 'Tax-Free 절감액',
                  value: '${moneyKrw.format(metrics.taxFreeSavingsKrw)} KRW',
                  secondaryValue: _formatForeignAmounts(
                    metrics.taxFreeSavingsByCurrency,
                    moneyFx,
                  ),
                  icon: Icons.savings_rounded,
                  colors: const [Color(0xFF34D399), Color(0xFF10B981)],
                ),
                _kpiCard(
                  context,
                  title: '환율 비교',
                  value: _avgVsNowValue(metrics.exchangeComparisons, moneyFx),
                  secondaryValue: _avgVsNowSub(
                    metrics.exchangeComparisons,
                    moneyFx,
                  ),
                  icon: Icons.trending_up_rounded,
                  colors: const [Color(0xFF4B5563), Color(0xFF1F2937)],
                ),
              ],
            ),
            const SizedBox(height: 16),
            _panel(
              context,
              title: '카테고리별 지출 비중',
              child: _buildCategoryPie(
                context,
                metrics.categoryKrw,
                metrics.categoryForeignByCategory,
              ),
            ),
            const SizedBox(height: 12),
            _panel(
              context,
              title: '일자별 지출 추이',
              child: _buildDailyLineChart(context, metrics.linePoints),
            ),
          ],
        ),
      ),
    );
  }

  String _formatForeignAmounts(
    Map<String, double> values,
    NumberFormat formatter,
  ) {
    final entries =
        values.entries.where((e) => e.value.abs() > 0.000001).toList()
          ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
    if (entries.isEmpty) return '-';
    return entries
        .map((e) {
          final sign = e.value < 0 ? '-' : '';
          return '$sign${formatter.format(e.value.abs())}${e.key.toUpperCase()}';
        })
        .join(' · ');
  }

  String _avgVsNowValue(
    List<ExchangeComparison> comparisons,
    NumberFormat formatter,
  ) {
    if (comparisons.isEmpty) return '-';
    final sorted = [...comparisons]
      ..sort((a, b) => b.nowRateDisplay.compareTo(a.nowRateDisplay));
    final first = sorted.first;
    return '내 평균 ${formatter.format(first.avgRateDisplay)} ${first.currency}';
  }

  String? _avgVsNowSub(
    List<ExchangeComparison> comparisons,
    NumberFormat formatter,
  ) {
    if (comparisons.isEmpty) return '데이터 부족';
    final sorted = [...comparisons]
      ..sort((a, b) => b.nowRateDisplay.compareTo(a.nowRateDisplay));
    final first = sorted.first;
    final sign = first.diffPct > 0 ? '▲' : (first.diffPct < 0 ? '▼' : '');
    return '현재 ${formatter.format(first.nowRateDisplay)} ${first.currency} ($sign${first.diffPct.abs().toStringAsFixed(2)}%)';
  }

  Widget _buildCategoryPie(
    BuildContext context,
    Map<String, double> categoryKrw,
    Map<String, Map<String, double>> categoryForeignByCategory,
  ) {
    if (categoryKrw.isEmpty) {
      return Text('지출 데이터가 없어요.', style: Theme.of(context).textTheme.bodySmall);
    }

    final entries =
        categoryKrw.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final total = entries.fold<double>(0, (a, b) => a + b.value);
    final moneyKrw = NumberFormat('#,##0', 'ko_KR');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 210,
          child: PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: 44,
              sections: List.generate(entries.length, (i) {
                final e = entries[i];
                final pct = total == 0 ? 0 : (e.value / total) * 100;
                return PieChartSectionData(
                  value: e.value,
                  color: _chartPalette[i % _chartPalette.length],
                  radius: 72,
                  title: '${pct.toStringAsFixed(0)}%',
                  titleStyle: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: List.generate(entries.length, (i) {
            final e = entries[i];
            final pct = total == 0 ? 0 : (e.value / total) * 100;
            final foreign = _formatForeignAmounts(
              categoryForeignByCategory[e.key] ?? const <String, double>{},
              NumberFormat('#,##0.00', 'en_US'),
            );
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.8),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x11000000)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: _chartPalette[i % _chartPalette.length],
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${e.key} ${pct.toStringAsFixed(1)}% (${moneyKrw.format(e.value)} KRW${foreign == '-' ? '' : ' / $foreign'})',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildDailyLineChart(BuildContext context, List<DailyPoint> points) {
    if (points.isEmpty) {
      return Text('지출 데이터가 없어요.', style: Theme.of(context).textTheme.bodySmall);
    }

    final maxY = points.fold<double>(0, (a, b) => a > b.krw ? a : b.krw);
    final axisMax = maxY <= 0 ? 1000.0 : maxY * 1.2;

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: points.last.x,
          minY: 0,
          maxY: axisMax,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: axisMax / 4,
            getDrawingHorizontalLine:
                (value) =>
                    const FlLine(color: Color(0x11000000), strokeWidth: 1),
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
                reservedSize: 44,
                interval: axisMax / 4,
                getTitlesWidget: (value, meta) {
                  final text =
                      value >= 10000
                          ? '${(value / 10000).toStringAsFixed(0)}만'
                          : value.toStringAsFixed(0);
                  return Text(
                    text,
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval:
                    points.length <= 6 ? 1 : (points.length / 5).ceilToDouble(),
                getTitlesWidget: (value, meta) {
                  final idx = value.round();
                  if (idx < 0 || idx >= points.length)
                    return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      points[idx].label,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.black54,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineTouchData: LineTouchData(
            enabled: true,
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF1F2937),
              getTooltipItems:
                  (spots) =>
                      spots.map((s) {
                        final p = points[s.x.round()];
                        return LineTooltipItem(
                          '${p.label}\n${NumberFormat('#,##0', 'ko_KR').format(s.y)} KRW${p.foreignSummary == '-' ? '' : '\n${p.foreignSummary}'}',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                      }).toList(),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              isCurved: true,
              barWidth: 3,
              gradient: const LinearGradient(colors: _lineGradient),
              spots: points.map((e) => FlSpot(e.x, e.krw)).toList(),
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, percent, bar, index) {
                  return FlDotCirclePainter(
                    radius: 3.5,
                    color: Colors.white,
                    strokeWidth: 2.4,
                    strokeColor: _lineGradient[index % _lineGradient.length],
                  );
                },
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _lineGradient.first.withOpacity(0.32),
                    _lineGradient.last.withOpacity(0.03),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panel(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.74),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x12FFFFFF)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty) ...[
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
          ],
          child,
        ],
      ),
    );
  }

  Widget _kpiCard(
    BuildContext context, {
    required String title,
    required String value,
    String? secondaryValue,
    required IconData icon,
    required List<Color> colors,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.last.withOpacity(0.35),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white.withOpacity(0.95), size: 18),
          const SizedBox(height: 5),
          Text(
            title,
            style: GoogleFonts.notoSansKr(
              color: Colors.white.withOpacity(0.85),
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: GoogleFonts.notoSansKr(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 17,
                letterSpacing: -0.5,
              ),
            ),
          ),
          if (secondaryValue != null) ...[
            const SizedBox(height: 1),
            Text(
              secondaryValue,
              style: GoogleFonts.notoSansKr(
                color: Colors.white.withOpacity(0.9),
                fontWeight: FontWeight.w700,
                fontSize: 10,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }

  static const Map<String, int> _currencyUnits = {'JPY': 100, 'VND': 1};
}

class TripMetrics {
  const TripMetrics({
    required this.totalKrw,
    required this.totalExchangedKrw,
    required this.dailyAverageKrw,
    required this.taxFreeSavingsKrw,
    required this.categoryKrw,
    required this.categoryForeignByCategory,
    required this.linePoints,
    required this.exchangedByCurrency,
    required this.spentByCurrency,
    required this.dailyAverageByCurrency,
    required this.taxFreeSavingsByCurrency,
    required this.remainByCurrency,
    required this.remainKrwEstimate,
    required this.exchangeComparisons,
  });

  final double totalKrw;
  final double totalExchangedKrw;
  final double dailyAverageKrw;
  final double taxFreeSavingsKrw;
  final Map<String, double> categoryKrw;
  final Map<String, Map<String, double>> categoryForeignByCategory;
  final List<DailyPoint> linePoints;
  final Map<String, double> exchangedByCurrency;
  final Map<String, double> spentByCurrency;
  final Map<String, double> dailyAverageByCurrency;
  final Map<String, double> taxFreeSavingsByCurrency;
  final Map<String, double> remainByCurrency;
  final double remainKrwEstimate;
  final List<ExchangeComparison> exchangeComparisons;
}

class DailyPoint {
  const DailyPoint(this.x, this.krw, this.label, this.foreignSummary);
  final double x;
  final double krw;
  final String label;
  final String foreignSummary;
}

class ExchangeComparison {
  const ExchangeComparison({
    required this.currency,
    required this.avgRateDisplay,
    required this.nowRateDisplay,
    required this.diffPct,
  });

  final String currency;
  final double avgRateDisplay;
  final double nowRateDisplay;
  final double diffPct;
}

class CalendarData {
  const CalendarData({
    this.trips = const [],
    this.purchases = const [],
    this.exchanges = const [],
    this.latestRates = const {},
  });

  final List<TravelTrip> trips;
  final List<PurchaseRecord> purchases;
  final List<ExchangeRecord> exchanges;
  final Map<String, ExchangeRateSnapshot> latestRates;
}
