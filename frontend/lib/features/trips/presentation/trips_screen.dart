import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:postgrest/postgrest.dart';

import 'package:taxtrip_app/features/exchange/data/exchange_rates_repository.dart';
import 'package:taxtrip_app/features/exchange/data/exchange_records_repository.dart';
import 'package:taxtrip_app/features/exchange/models/exchange_rate.dart';
import 'package:taxtrip_app/features/exchange/models/exchange_record.dart';
import 'package:taxtrip_app/features/purchases/data/purchases_repository.dart';
import 'package:taxtrip_app/features/purchases/models/purchase_record.dart';
import 'package:taxtrip_app/features/trips/data/trips_repository.dart';
import 'package:taxtrip_app/features/trips/models/travel_trip.dart';

class TripsScreen extends StatefulWidget {
  const TripsScreen({
    super.key,
    this.appBarTitle = '여행 캘린더',
    this.appBarActions,
  });

  final String appBarTitle;
  final List<Widget>? appBarActions;

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

// 브랜드 테마 컬러
const _teal = Color(0xFF14B8A6);
const _rose = Color(0xFFE11D48); // 일요일/경고용

class _TripsScreenState extends State<TripsScreen> {
  final _tripsRepo = TripsRepository();
  final _purchasesRepo = PurchasesRepository();
  final _exchangeRecordsRepo = ExchangeRecordsRepository();
  final _exchangeRatesRepo = ExchangeRatesRepository();

  late Future<_CalendarData> _future;
  late DateTime _visibleMonth;
  DateTime _selectedDate = DateTime.now();
  String _tripFilter = 'all';

  static const _weekdayLabels = ['일', '월', '화', '수', '목', '금', '토'];

  static const _currencyUnits = {
    'JPY': 100, // 100 JPY unit
    'VND': 100, // 100 VND unit (likely)
    'IDR': 100, // 100 IDR unit (likely)
  };

  static const _coral = Color(0xFFFF6B6B);
  static const _skyBlue = Color(0xFF4EC9E1);

  Color _weekdayHeaderColor(int index, BuildContext context) {
    if (index == 0) return _coral;
    if (index == 6) return _skyBlue;
    return const Color(0xFF555555);
  }

  @override
  void initState() {
    super.initState();
    _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
    _future = _load();
  }

  Future<_CalendarData> _load() async {
    final trips = await _tripsRepo.listMyTrips();
    final purchases = await _purchasesRepo.listForTrips(
      trips.map((e) => e.id).toList(),
    );
    final exchanges = await _exchangeRecordsRepo.listForTrips(
      trips.map((e) => e.id).toList(),
    );
    final currencies = <String>{
      'USD',
      ...purchases.map((e) => e.localCurrency.toUpperCase()),
      ...exchanges.map((e) => e.foreignCurrency.toUpperCase()),
    };
    final latestRates = await _exchangeRatesRepo.latestForCurrencies(
      currencies,
    );
    return _CalendarData(
      trips: trips,
      purchases: purchases,
      exchanges: exchanges,
      latestRates: latestRates,
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _changeMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(
        _visibleMonth.year,
        _visibleMonth.month + delta,
        1,
      );
    });
  }

  Color _tripColor(String tripId) {
    const colors = [
      Color(0xFFFF6B6B), // 산호
      Color(0xFF4EC9E1), // 하늘
      Color(0xFF43C6AC), // 민트
      Color(0xFFFFAB5E), // 오렌지
      Color(0xFFB57BEA), // 라벤더
      Color(0xFFFFC85E), // 황금
      Color(0xFF6EC6FF), // 소다
      Color(0xFFFF8FAB), // 핑크
    ];
    final index = tripId.hashCode.abs() % colors.length;
    return colors[index];
  }

  double? _weightedRate(
    List<ExchangeRecord> records, {
    String? tripId,
    required String currency,
  }) {
    final filtered = records.where(
      (e) =>
          e.foreignCurrency.toUpperCase() == currency.toUpperCase() &&
          (tripId == null ? true : e.tripId == tripId),
    );
    double sumKrw = 0;
    double sumForeign = 0;
    for (final r in filtered) {
      sumKrw += r.krwAmount;
      sumForeign += r.foreignAmount;
    }
    if (sumKrw <= 0 || sumForeign <= 0) return null;
    return sumKrw / sumForeign;
  }

  double? _effectiveRate({
    required PurchaseRecord purchase,
    required List<ExchangeRecord> exchanges,
    required Map<String, ExchangeRateSnapshot> latestRates,
  }) {
    final fromTrip = _weightedRate(
      exchanges,
      tripId: purchase.tripId,
      currency: purchase.localCurrency,
    );
    if (fromTrip != null) return fromTrip;

    final fromUser = _weightedRate(exchanges, currency: purchase.localCurrency);
    if (fromUser != null) return fromUser;

    return latestRates[purchase.localCurrency.toUpperCase()]?.rate;
  }

  double? _purchaseKrw({
    required PurchaseRecord purchase,
    required List<ExchangeRecord> exchanges,
    required Map<String, ExchangeRateSnapshot> latestRates,
  }) {
    final rate = _effectiveRate(
      purchase: purchase,
      exchanges: exchanges,
      latestRates: latestRates,
    );
    if (rate == null) return null;
    return purchase.localAmount * rate;
  }

  Future<void> _openExchangeRegisterSheet(List<TravelTrip> trips) async {
    if (trips.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('먼저 여행을 등록해 주세요.')));
      return;
    }
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (ctx) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: _AddExchangeSheet(trips: trips, initialDate: _selectedDate),
          ),
    );
    if (created == true) _reload();
  }

  Future<void> _openTripAnalysisDashboard(_CalendarData data) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (ctx) => _TripAnalysisDashboard(
            data: data,
            krwForPurchase:
                (p) => _purchaseKrw(
                  purchase: p,
                  exchanges: data.exchanges,
                  latestRates: data.latestRates,
                ),
          ),
    );
  }

  Future<void> _openCreateMenu(List<TravelTrip> trips) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder:
          (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.flight_takeoff),
                  title: const Text('여행 등록'),
                  onTap: () => Navigator.pop(ctx, 'trip'),
                ),
                ListTile(
                  leading: const Icon(Icons.receipt_long),
                  title: const Text('지출 등록'),
                  enabled: trips.isNotEmpty,
                  subtitle:
                      trips.isEmpty ? const Text('먼저 여행을 등록해 주세요.') : null,
                  onTap:
                      trips.isEmpty
                          ? null
                          : () => Navigator.pop(ctx, 'purchase'),
                ),
                ListTile(
                  leading: const Icon(Icons.currency_exchange),
                  title: const Text('환전 등록'),
                  enabled: trips.isNotEmpty,
                  subtitle:
                      trips.isEmpty ? const Text('먼저 여행을 등록해 주세요.') : null,
                  onTap:
                      trips.isEmpty
                          ? null
                          : () => Navigator.pop(ctx, 'exchange'),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
    );

    if (!mounted || selected == null) return;

    if (selected == 'trip') {
      final created = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder:
            (ctx) => Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: const _AddTripSheet(),
            ),
      );
      if (created == true) _reload();
      return;
    }

    if (selected == 'purchase') {
      final created = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder:
            (ctx) => Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: _AddPurchaseGlobalSheet(
                trips: trips,
                initialDate: _selectedDate,
              ),
            ),
      );
      if (created == true) _reload();
      return;
    }

    if (selected == 'exchange') {
      await _openExchangeRegisterSheet(trips);
    }
  }

  void _openDayDetail({
    required DateTime date,
    required List<TravelTrip> trips,
    required List<PurchaseRecord> purchases,
    required List<ExchangeRecord> exchanges,
    required Map<String, ExchangeRateSnapshot> latestRates,
    required Map<String, TravelTrip> tripById,
  }) {
    final day = _dateOnly(date);
    final dayTrips =
        trips.where((t) {
          final s = _dateOnly(t.startDate);
          final e = _dateOnly(t.endDate);
          return !day.isBefore(s) && !day.isAfter(e);
        }).toList();
    final dayPurchases =
        purchases.where((p) {
          if (p.purchaseDate == null) return false;
          return _sameDate(_dateOnly(p.purchaseDate!), day);
        }).toList();

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final money = NumberFormat('#,##0.00', 'en_US');
        return SafeArea(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 520),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat('yyyy년 M월 d일(E)', 'ko').format(day),
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 14),
                    Text('여행 일정', style: Theme.of(ctx).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    if (dayTrips.isEmpty)
                      const Text('해당 날짜에 포함된 여행이 없습니다.')
                    else
                      ...dayTrips.map(
                        (t) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _tripColor(t.id),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${t.name} (${DateFormat.Md('ko').format(t.startDate)} ~ ${DateFormat.Md('ko').format(t.endDate)})',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text('지출 내역', style: Theme.of(ctx).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    if (dayPurchases.isEmpty)
                      const Text('해당 날짜 지출이 없습니다.')
                    else
                      ...dayPurchases.map((p) {
                        final tripName = tripById[p.tripId]?.name ?? '여행 미확정';
                        final krw = _purchaseKrw(
                          purchase: p,
                          exchanges: exchanges,
                          latestRates: latestRates,
                        );

                        final hasRefund = p.isTaxFree;
                        final refundText =
                            p.taxFreeAmount != null
                                ? '${money.format(p.taxFreeAmount)} ${p.localCurrency}'
                                : '약 8% 추정';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFEEEEEE)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.03),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.itemName,
                                      style: GoogleFonts.notoSansKr(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: const Color(0xFF333333),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0F0F0),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '[$tripName]',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: Color(0xFF888888),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    '${money.format(p.localAmount)} ${p.localCurrency}',
                                    style: GoogleFonts.notoSansKr(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                      color: const Color(0xFF4EC9E1),
                                    ),
                                  ),
                                  if (krw != null) ...[
                                    const SizedBox(width: 6),
                                    Text(
                                      '(약 ${money.format(krw)} KRW)',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFFAAAAAA),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _buildBadge(
                                    label: p.category,
                                    color: const Color(0xFFE3F2FD),
                                    textColor: const Color(0xFF1976D2),
                                    icon: _getCategoryIcon(p.category),
                                  ),
                                  if (p.category == '쇼핑' &&
                                      p.subCategory != null)
                                    _buildBadge(
                                      label: p.subCategory!,
                                      color: const Color(0xFFFFF3E0),
                                      textColor: const Color(0xFFE65100),
                                    ),
                                  if (hasRefund)
                                    _buildBadge(
                                      label: 'Tax-Free ($refundText)',
                                      color: const Color(0xFFE0F7FA),
                                      textColor: const Color(0xFF006064),
                                    ),
                                  if (p.isCustomsTarget)
                                    _buildBadge(
                                      label: '관세 계산 대상',
                                      color: const Color(0xFFFFEBEE),
                                      textColor: const Color(0xFFC62828),
                                    )
                                  else
                                    _buildBadge(
                                      label: '국내 미반입(면세)',
                                      color: const Color(0xFFF5F5F5),
                                      textColor: const Color(0xFF757575),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('닫기'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width;
    final compact = screenW < 860;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('📍  '),
            Text(
              widget.appBarTitle,
              style: GoogleFonts.notoSansKr(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ],
        ),
        actions: widget.appBarActions,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFFF9A6C), Color(0xFFFF6B6B)],
            ),
          ),
        ),
      ),
      drawer: FutureBuilder<_CalendarData>(
        future: _future,
        builder: (context, snapshot) {
          final data = snapshot.data ?? const _CalendarData();
          return Drawer(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 20),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFF9A6C), Color(0xFFFF6B6B)],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.flight_takeoff_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'TaxTrip',
                        style: GoogleFonts.notoSansKr(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '해외여행 소비 가계부',
                        style: GoogleFonts.notoSansKr(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      _DrawerTile(
                        icon: Icons.calendar_month_rounded,
                        label: '캘린더',
                        onTap: () => Navigator.pop(context),
                      ),
                      _DrawerTile(
                        icon: Icons.currency_exchange_rounded,
                        label: '환전 등록',
                        onTap: () async {
                          Navigator.pop(context);
                          await _openExchangeRegisterSheet(data.trips);
                        },
                      ),
                      _DrawerTile(
                        icon: Icons.bar_chart_rounded,
                        label: '여행 분석',
                        onTap: () async {
                          Navigator.pop(context);
                          await _openTripAnalysisDashboard(data);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
      body: FutureBuilder<_CalendarData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6B6B)),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SelectableText('불러오기 실패: ${snapshot.error}'),
              ),
            );
          }

          final data =
              snapshot.data ?? const _CalendarData(trips: [], purchases: []);
          final tripById = {for (final t in data.trips) t.id: t};

          final visibleTrips =
              _tripFilter == 'all'
                  ? data.trips
                  : data.trips.where((t) => t.id == _tripFilter).toList();
          final visiblePurchases =
              _tripFilter == 'all'
                  ? data.purchases
                  : data.purchases
                      .where((p) => p.tripId == _tripFilter)
                      .toList();

          return Column(
            children: [
              // 필터 + 월 이동 카드
              Container(
                margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF6B6B).withOpacity(0.10),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _tripFilter,
                          isExpanded: true,
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: Color(0xFFFF6B6B),
                          ),
                          style: GoogleFonts.notoSansKr(
                            color: const Color(0xFF333333),
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: 'all',
                              child: Text('📋  전체 여행'),
                            ),
                            ...data.trips.map(
                              (t) => DropdownMenuItem(
                                value: t.id,
                                child: Text('📍  ${t.name}'),
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            setState(() => _tripFilter = v);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0EE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => _changeMonth(-1),
                            icon: const Icon(
                              Icons.chevron_left_rounded,
                              color: Color(0xFFFF6B6B),
                            ),
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(),
                          ),
                          Text(
                            DateFormat('yyyy년 M월', 'ko').format(_visibleMonth),
                            style: GoogleFonts.notoSansKr(
                              fontSize: compact ? 13 : 15,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFFF6B6B),
                            ),
                          ),
                          IconButton(
                            onPressed: () => _changeMonth(1),
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              color: Color(0xFFFF6B6B),
                            ),
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 나의 직구 대시보드
              _TaxLimitDashboard(
                purchases: visiblePurchases,
                latestRates: data.latestRates,
                tripName:
                    _tripFilter == 'all'
                        ? '전체 여행'
                        : (tripById[_tripFilter]?.name ?? ''),
              ),

              // 요일 헤더
              Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children:
                      _weekdayLabels
                          .asMap()
                          .entries
                          .map(
                            (entry) => Expanded(
                              child: Text(
                                entry.value,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.notoSansKr(
                                  color: _weekdayHeaderColor(
                                    entry.key,
                                    context,
                                  ),
                                  fontWeight: FontWeight.w700,
                                  fontSize: compact ? 12 : 13,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                ),
              ),

              // 캘린더 그리드
              Expanded(
                child: _UnifiedCalendar(
                  month: _visibleMonth,
                  selectedDate: _selectedDate,
                  trips: visibleTrips,
                  purchases: visiblePurchases,
                  compact: compact,
                  tripColor: _tripColor,
                  onDayTap: (d) {
                    setState(() => _selectedDate = d);
                    _openDayDetail(
                      date: d,
                      trips: visibleTrips,
                      purchases: visiblePurchases,
                      exchanges: data.exchanges,
                      latestRates: data.latestRates,
                      tripById: tripById,
                    );
                  },
                  tripById: tripById,
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FutureBuilder<_CalendarData>(
        future: _future,
        builder: (context, snapshot) {
          final trips = snapshot.data?.trips ?? const <TravelTrip>[];
          return FloatingActionButton.extended(
            onPressed: () => _openCreateMenu(trips),
            icon: const Icon(Icons.add_circle_outline_rounded),
            label: Text(
              '등록하기',
              style: GoogleFonts.notoSansKr(fontWeight: FontWeight.w700),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBadge({
    required String label,
    required Color color,
    required Color textColor,
    String? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Text(icon, style: const TextStyle(fontSize: 10)),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: GoogleFonts.notoSansKr(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  String _getCategoryIcon(String category) {
    switch (category) {
      case '쇼핑':
        return '🛍';
      case '식비':
        return '🍽';
      case '교통':
        return '🚌';
      case '숙박':
        return '🏨';
      default:
        return '🧾';
    }
  }
}

class _UnifiedCalendar extends StatelessWidget {
  const _UnifiedCalendar({
    required this.month,
    required this.selectedDate,
    required this.trips,
    required this.purchases,
    required this.compact,
    required this.tripColor,
    required this.onDayTap,
    required this.tripById,
  });

  final DateTime month;
  final DateTime selectedDate;
  final List<TravelTrip> trips;
  final List<PurchaseRecord> purchases;
  final bool compact;
  final Color Function(String tripId) tripColor;
  final ValueChanged<DateTime> onDayTap;
  final Map<String, TravelTrip> tripById;

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final startOffset = first.weekday % 7;
    final gridStart = first.subtract(Duration(days: startOffset));

    final purchaseByDate = <DateTime, List<PurchaseRecord>>{};
    for (final p in purchases) {
      if (p.purchaseDate == null) continue;
      final key = _dateOnly(p.purchaseDate!);
      purchaseByDate.putIfAbsent(key, () => []).add(p);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 760 || compact;
        final tripChipLimit = narrow ? 1 : 2;
        final purchaseChipLimit = narrow ? 1 : 2;
        final cellAspect = narrow ? 0.74 : 0.90;

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(narrow ? 6 : 12, 0, narrow ? 6 : 12, 12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: cellAspect,
            mainAxisSpacing: 1,
            crossAxisSpacing: 1,
          ),
          itemCount: 42,
          itemBuilder: (context, index) {
            final d = gridStart.add(Duration(days: index));
            final day = _dateOnly(d);

            final inMonth = d.month == month.month;
            final isWeekend =
                d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
            final isSelected = _sameDate(day, _dateOnly(selectedDate));
            final now = DateTime.now();
            final isToday = _sameDate(
              day,
              DateTime(now.year, now.month, now.day),
            );

            final dayTrips =
                trips.where((t) {
                  final s = _dateOnly(t.startDate);
                  final e = _dateOnly(t.endDate);
                  return !day.isBefore(s) && !day.isAfter(e);
                }).toList();
            final dayPurchases =
                purchaseByDate[day] ?? const <PurchaseRecord>[];

            // ?? ? 諛곌꼍 ??????????????????????????????????
            Color? bg;
            if (!inMonth) {
              bg = const Color(0xFFF5F5F5);
            } else if (isSelected) {
              bg = const Color(0xFFFF6B6B).withOpacity(0.12);
            } else if (isToday) {
              bg = const Color(0xFFFFF0EE);
            } else if (d.weekday == DateTime.sunday) {
              bg = const Color(0xFFFF6B6B).withOpacity(0.05);
            } else if (d.weekday == DateTime.saturday) {
              bg = const Color(0xFF4EC9E1).withOpacity(0.06);
            } else {
              bg = Colors.white;
            }

            // 날짜 숫자 색상
            Color dayColor;
            if (!inMonth) {
              dayColor = Colors.grey.shade400;
            } else if (d.weekday == DateTime.sunday) {
              dayColor = const Color(0xFFFF6B6B);
            } else if (d.weekday == DateTime.saturday) {
              dayColor = const Color(0xFF4EC9E1);
            } else {
              dayColor = const Color(0xFF333333);
            }

            return InkWell(
              onTap: () => onDayTap(day),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.fromLTRB(
                  narrow ? 2 : 4,
                  3,
                  narrow ? 2 : 4,
                  2,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border:
                      isSelected
                          ? Border.all(color: const Color(0xFFFF6B6B), width: 2)
                          : isToday
                          ? Border.all(
                            color: const Color(0xFFFF6B6B).withOpacity(0.5),
                            width: 1.5,
                          )
                          : Border.all(color: Colors.grey.shade200, width: 0.5),
                  boxShadow:
                      isSelected
                          ? [
                            BoxShadow(
                              color: const Color(0xFFFF6B6B).withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                          : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 날짜 숫자 + TODAY 배지
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (isToday)
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: narrow ? 3 : 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6B6B),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${d.day}',
                              style: TextStyle(
                                fontSize: narrow ? 10 : 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          )
                        else
                          Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: narrow ? 11 : 12,
                              fontWeight:
                                  isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                              color: dayColor,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    ...dayTrips
                        .take(tripChipLimit)
                        .map(
                          (t) => Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 2),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tripColor(t.id),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              narrow ? t.name : '여행: ${t.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: narrow ? 9 : 10,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ...dayPurchases.take(purchaseChipLimit).map((p) {
                      final tripName = tripById[p.tripId]?.name ?? '';
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4EC9E1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          narrow ? p.itemName : '$tripName - ${p.itemName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: narrow ? 9 : 10,
                            color: Colors.white,
                          ),
                        ),
                      );
                    }),
                    if (dayTrips.length + dayPurchases.length >
                        tripChipLimit + purchaseChipLimit)
                      Text(
                        '+${dayTrips.length + dayPurchases.length - (tripChipLimit + purchaseChipLimit)}',
                        style: TextStyle(
                          fontSize: narrow ? 9 : 10,
                          color: const Color(0xFFFF6B6B),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AddTripSheet extends StatefulWidget {
  const _AddTripSheet();

  @override
  State<_AddTripSheet> createState() => _AddTripSheetState();
}

class _AddTripSheetState extends State<_AddTripSheet> {
  final _name = TextEditingController();
  final _repo = TripsRepository();
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _start = d);
  }

  Future<void> _pickEnd() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _end = d);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() {
        _error = '여행 이름을 입력해 주세요.';
        _busy = false;
      });
      return;
    }
    if (_end.isBefore(_start)) {
      setState(() {
        _error = '종료일은 시작일 이후여야 합니다.';
        _busy = false;
      });
      return;
    }

    try {
      await _repo.create(name: name, startDate: _start, endDate: _end);
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('여행 등록', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: '여행 이름',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('시작일'),
              subtitle: Text(DateFormat('yyyy-MM-dd').format(_start)),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickStart,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('종료일'),
              subtitle: Text(DateFormat('yyyy-MM-dd').format(_end)),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickEnd,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('저장'),
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _AddPurchaseGlobalSheet extends StatefulWidget {
  const _AddPurchaseGlobalSheet({
    required this.trips,
    required this.initialDate,
  });

  final List<TravelTrip> trips;
  final DateTime initialDate;

  @override
  State<_AddPurchaseGlobalSheet> createState() =>
      _AddPurchaseGlobalSheetState();
}

class _AddPurchaseGlobalSheetState extends State<_AddPurchaseGlobalSheet> {
  final _item = TextEditingController();
  final _amount = TextEditingController();
  final _memo = TextEditingController();
  final _taxFreeAmount = TextEditingController();
  final _repo = PurchasesRepository();

  late String _tripId;
  String _currency = 'USD';
  String _category = '쇼핑';
  late DateTime _purchaseDate;
  bool _isTaxFree = false;
  bool _isCustomsTarget = true;
  String _subCategory = '일반잡화(15%)';
  bool _busy = false;
  String? _error;

  static const _categories = ['쇼핑', '식비', '교통', '숙박', '기타'];
  static const _subCategories = [
    '일반잡화(15%)',
    '의류/신발(25%)',
    '가방/시계(20%)',
    '전자기기(10%)',
    '화장품(20%)',
    '도서(0%)',
    '주류/담배/향수(별도면세)',
  ];

  @override
  void initState() {
    super.initState();
    _tripId = widget.trips.first.id;
    _purchaseDate = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
  }

  @override
  void dispose() {
    _item.dispose();
    _amount.dispose();
    _memo.dispose();
    _taxFreeAmount.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _purchaseDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _purchaseDate = d);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final item = _item.text.trim();
    if (item.isEmpty) {
      setState(() {
        _error = '품목을 입력해 주세요.';
        _busy = false;
      });
      return;
    }

    final raw = _amount.text.replaceAll(',', '').trim();
    final value = double.tryParse(raw);
    if (value == null || value < 0) {
      setState(() {
        _error = '금액은 숫자로 입력해 주세요.';
        _busy = false;
      });
      return;
    }

    final taxFreeRaw = _taxFreeAmount.text.replaceAll(',', '').trim();
    final taxFreeAmount =
        taxFreeRaw.isEmpty ? null : double.tryParse(taxFreeRaw);

    try {
      await _repo.create(
        tripId: _tripId,
        itemName: item,
        localCurrency: _currency,
        localAmount: value,
        category: _category,
        purchaseDate: _purchaseDate,
        memo: _memo.text.trim().isEmpty ? null : _memo.text.trim(),
        isTaxFree: _isTaxFree,
        taxFreeAmount: taxFreeAmount,
        isCustomsTarget: _isCustomsTarget,
        subCategory: _category == '쇼핑' ? _subCategory : null,
      );
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('지출 등록', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _tripId,
              decoration: const InputDecoration(
                labelText: '여행 선택',
                border: OutlineInputBorder(),
              ),
              items:
                  widget.trips
                      .map(
                        (t) =>
                            DropdownMenuItem(value: t.id, child: Text(t.name)),
                      )
                      .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _tripId = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _item,
              decoration: const InputDecoration(
                labelText: '품목',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: '현지 금액',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _currency,
                    decoration: const InputDecoration(
                      labelText: '통화',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'USD', child: Text('USD')),
                      DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                      DropdownMenuItem(value: 'JPY', child: Text('JPY')),
                      DropdownMenuItem(value: 'CNY', child: Text('CNY')),
                      DropdownMenuItem(value: 'GBP', child: Text('GBP')),
                      DropdownMenuItem(value: 'HKD', child: Text('HKD')),
                      DropdownMenuItem(value: 'TWD', child: Text('TWD')),
                      DropdownMenuItem(value: 'THB', child: Text('THB')),
                      DropdownMenuItem(value: 'PHP', child: Text('PHP')),
                      DropdownMenuItem(value: 'VND', child: Text('VND')),
                      DropdownMenuItem(value: 'IDR', child: Text('IDR')),
                      DropdownMenuItem(value: 'SGD', child: Text('SGD')),
                      DropdownMenuItem(value: 'AUD', child: Text('AUD')),
                      DropdownMenuItem(value: 'CAD', child: Text('CAD')),
                      DropdownMenuItem(value: 'CHF', child: Text('CHF')),
                      DropdownMenuItem(value: 'NZD', child: Text('NZD')),
                      DropdownMenuItem(value: 'INR', child: Text('INR')),
                      DropdownMenuItem(value: 'MYR', child: Text('MYR')),
                      DropdownMenuItem(value: 'MNT', child: Text('MNT')),
                      DropdownMenuItem(value: 'MOP', child: Text('MOP')),
                    ],
                    onChanged: (v) => setState(() => _currency = v ?? 'USD'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(
                labelText: '移댄뀒怨좊━',
                border: OutlineInputBorder(),
              ),
              items:
                  _categories
                      .map(
                        (c) =>
                            DropdownMenuItem<String>(value: c, child: Text(c)),
                      )
                      .toList(),
              onChanged: (v) {
                setState(() {
                  _category = v ?? '쇼핑';
                  if (_category == '식비' ||
                      _category == '교통' ||
                      _category == '숙박') {
                    _isCustomsTarget = false;
                  } else {
                    _isCustomsTarget = true;
                  }
                });
              },
            ),
            if (_category == '쇼핑') ...[
              const SizedBox(height: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '세부 품목 (관세율 자동 계산)',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children:
                        _AddPurchaseGlobalSheetState._subCategories
                            .map(
                              (sc) => ChoiceChip(
                                label: Text(
                                  sc,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                selected: _subCategory == sc,
                                onSelected: (selected) {
                                  if (selected)
                                    setState(() => _subCategory = sc);
                                },
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                            )
                            .toList(),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('국내 반입 (면세 계산 대상)'),
              subtitle: const Text('현지에서 소비한 식비/숙박비/교통비는 제외됩니다.'),
              value: _isCustomsTarget,
              onChanged: (v) => setState(() => _isCustomsTarget = v),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              title: const Text('택스프리(Tax-Free) 적용'),
              subtitle: const Text('현지에서 면세 환급을 받을 예정이거나 이미 받은 항목입니다.'),
              value: _isTaxFree,
              onChanged: (v) => setState(() => _isTaxFree = v),
              contentPadding: EdgeInsets.zero,
            ),
            if (_isTaxFree) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _taxFreeAmount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '환급 예상 금액 ($_currency)',
                  border: const OutlineInputBorder(),
                  helperText:
                      '정확한 환급액을 모르시면 비워두세요.\n(미입력 시 통상 환급률 8%를 자동 추정 적용합니다)',
                  helperMaxLines: 2,
                ),
              ),
            ],
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('구매일'),
              subtitle: Text(DateFormat('yyyy-MM-dd').format(_purchaseDate)),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickDate,
            ),
            TextField(
              controller: _memo,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '메모 (선택)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('저장'),
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _AddExchangeSheet extends StatefulWidget {
  const _AddExchangeSheet({required this.trips, required this.initialDate});

  final List<TravelTrip> trips;
  final DateTime initialDate;

  @override
  State<_AddExchangeSheet> createState() => _AddExchangeSheetState();
}

class _AddExchangeSheetState extends State<_AddExchangeSheet> {
  final _rate = TextEditingController();
  final _krw = TextEditingController();
  final _note = TextEditingController();
  final _repo = ExchangeRecordsRepository();

  late String _tripId;
  String _currency = 'USD';
  late DateTime _recordDate;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tripId = widget.trips.first.id;
    _recordDate = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
  }

  @override
  void dispose() {
    _rate.dispose();
    _krw.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _recordDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _recordDate = d);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final rate = double.tryParse(_rate.text.replaceAll(',', '').trim());
    final krwAmount = double.tryParse(_krw.text.replaceAll(',', '').trim());
    if (rate == null || rate <= 0) {
      setState(() {
        _error = '환율은 0보다 큰 숫자로 입력해 주세요.';
        _busy = false;
      });
      return;
    }
    if (krwAmount == null || krwAmount < 0) {
      setState(() {
        _error = '원화 금액은 숫자로 입력해 주세요.';
        _busy = false;
      });
      return;
    }

    final unit = _TripsScreenState._currencyUnits[_currency.toUpperCase()] ?? 1;
    final normalizedRate = rate / unit;

    try {
      await _repo.create(
        tripId: _tripId,
        recordDate: _recordDate,
        foreignCurrency: _currency,
        exchangeRate: normalizedRate,
        krwAmount: krwAmount,
        note: _note.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('환전 등록', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _tripId,
              decoration: const InputDecoration(
                labelText: '여행 선택',
                border: OutlineInputBorder(),
              ),
              items:
                  widget.trips
                      .map(
                        (t) =>
                            DropdownMenuItem(value: t.id, child: Text(t.name)),
                      )
                      .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _tripId = v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _currency,
                    decoration: const InputDecoration(
                      labelText: '통화',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'USD', child: Text('USD')),
                      DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                      DropdownMenuItem(value: 'JPY', child: Text('JPY')),
                      DropdownMenuItem(value: 'CNY', child: Text('CNY')),
                      DropdownMenuItem(value: 'GBP', child: Text('GBP')),
                      DropdownMenuItem(value: 'HKD', child: Text('HKD')),
                      DropdownMenuItem(value: 'TWD', child: Text('TWD')),
                      DropdownMenuItem(value: 'THB', child: Text('THB')),
                      DropdownMenuItem(value: 'PHP', child: Text('PHP')),
                      DropdownMenuItem(value: 'VND', child: Text('VND')),
                      DropdownMenuItem(value: 'IDR', child: Text('IDR')),
                      DropdownMenuItem(value: 'SGD', child: Text('SGD')),
                      DropdownMenuItem(value: 'AUD', child: Text('AUD')),
                      DropdownMenuItem(value: 'CAD', child: Text('CAD')),
                      DropdownMenuItem(value: 'CHF', child: Text('CHF')),
                      DropdownMenuItem(value: 'NZD', child: Text('NZD')),
                      DropdownMenuItem(value: 'INR', child: Text('INR')),
                      DropdownMenuItem(value: 'MYR', child: Text('MYR')),
                      DropdownMenuItem(value: 'MNT', child: Text('MNT')),
                      DropdownMenuItem(value: 'MOP', child: Text('MOP')),
                    ],
                    onChanged: (v) => setState(() => _currency = v ?? 'USD'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          _TripsScreenState._currencyUnits[_currency
                                      .toUpperCase()] ==
                                  100
                              ? '환율 (100 $_currency당)'
                              : '환율 (1 $_currency당)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _krw,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: '환전한 원화 금액',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('환전일'),
              subtitle: Text(DateFormat('yyyy-MM-dd').format(_recordDate)),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickDate,
            ),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '메모 (선택)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('저장'),
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}

class _TripAnalysisDashboard extends StatefulWidget {
  const _TripAnalysisDashboard({
    required this.data,
    required this.krwForPurchase,
    this.latestRates,
  });

  final _CalendarData data;
  final double? Function(PurchaseRecord) krwForPurchase;
  final Map<String, ExchangeRateSnapshot>? latestRates;

  @override
  State<_TripAnalysisDashboard> createState() => _TripAnalysisDashboardState();
}

class _TripAnalysisDashboardState extends State<_TripAnalysisDashboard> {
  String? _selectedTripId;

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
    final sorted = [...widget.data.trips]..sort((a, b) {
      final byEnd = b.endDate.compareTo(a.endDate);
      if (byEnd != 0) return byEnd;
      return b.startDate.compareTo(a.startDate);
    });
    if (sorted.isNotEmpty) {
      _selectedTripId = sorted.first.id;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sortedTrips = [...widget.data.trips]..sort((a, b) {
      final byEnd = b.endDate.compareTo(a.endDate);
      if (byEnd != 0) return byEnd;
      return b.startDate.compareTo(a.startDate);
    });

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
            widget.data.purchases.where((p) => p.tripId == selectedTrip.id).toList();
        final tripExchanges =
            widget.data.exchanges.where((e) => e.tripId == selectedTrip.id).toList();
        final metrics = _buildMetrics(
          trip: selectedTrip,
          purchases: tripPurchases,
          exchanges: tripExchanges,
        );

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

  _TripMetrics _buildMetrics({
    required TravelTrip trip,
    required List<PurchaseRecord> purchases,
    required List<ExchangeRecord> exchanges,
  }) {
    final categoryKrw = <String, double>{};
    final categoryForeignByCategory = <String, Map<String, double>>{};
    final exchangedForeign = <String, double>{};
    final spentForeign = <String, double>{};
    final taxFreeSavingsForeign = <String, double>{};
    final exchangeComparisons = <_ExchangeComparison>[];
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
      final nowRate = widget.data.latestRates?[currency]?.rate;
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

      final nowRateRaw = widget.data.latestRates?[currency]?.rate;
      if (nowRateRaw == null) continue;
      final unit = _TripsScreenState._currencyUnits[currency] ?? 1;
      final avgDisplay = avgRate * unit;
      final nowDisplay = nowRateRaw * unit;
      final pct =
          avgDisplay == 0
              ? 0.0
              : ((nowDisplay - avgDisplay) / avgDisplay) * 100;

      exchangeComparisons.add(
        _ExchangeComparison(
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
    final linePoints = <_DailyPoint>[];
    DateTime cursor = startDay;
    int index = 0;
    while (!cursor.isAfter(endDay)) {
      final foreignSummary = _formatForeignAmounts(
        dailyForeign[cursor] ?? const <String, double>{},
        moneyFx,
      );
      linePoints.add(
        _DailyPoint(
          index.toDouble(),
          dailyKrw[cursor] ?? 0,
          DateFormat('MM/dd').format(cursor),
          foreignSummary,
        ),
      );
      cursor = cursor.add(const Duration(days: 1));
      index++;
    }

    return _TripMetrics(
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
    _TripMetrics metrics,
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
              childAspectRatio: 2.0, // 오버플로 방지를 위해 비율 미세 조정 (높이 약간 확보)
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
                  secondaryValue: _avgVsNowSub(metrics.exchangeComparisons, moneyFx),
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
    List<_ExchangeComparison> comparisons,
    NumberFormat formatter,
  ) {
    if (comparisons.isEmpty) return '-';
    final sorted = [...comparisons]
      ..sort((a, b) => b.nowRateDisplay.compareTo(a.nowRateDisplay));
    final first = sorted.first;
    return '내 평균 ${formatter.format(first.avgRateDisplay)} ${first.currency}';
  }

  String? _avgVsNowSub(
    List<_ExchangeComparison> comparisons,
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

  Widget _buildDailyLineChart(BuildContext context, List<_DailyPoint> points) {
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
}

class _TripMetrics {
  const _TripMetrics({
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
  final List<_DailyPoint> linePoints;
  final Map<String, double> exchangedByCurrency;
  final Map<String, double> spentByCurrency;
  final Map<String, double> dailyAverageByCurrency;
  final Map<String, double> taxFreeSavingsByCurrency;
  final Map<String, double> remainByCurrency;
  final double remainKrwEstimate;
  final List<_ExchangeComparison> exchangeComparisons;
}

class _DailyPoint {
  const _DailyPoint(this.x, this.krw, this.label, this.foreignSummary);
  final double x;
  final double krw;
  final String label;
  final String foreignSummary;
}

class _ExchangeComparison {
  const _ExchangeComparison({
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

class _CalendarData {
  const _CalendarData({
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

// Drawer 메뉴 아이템
class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0EE),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: const Color(0xFFFF6B6B), size: 20),
      ),
      title: Text(
        label,
        style: GoogleFonts.notoSansKr(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: const Color(0xFF333333),
        ),
      ),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    );
  }
}

class _TaxLimitDashboard extends StatefulWidget {
  const _TaxLimitDashboard({
    required this.purchases,
    required this.latestRates,
    required this.tripName,
  });

  final List<PurchaseRecord> purchases;
  final Map<String, ExchangeRateSnapshot> latestRates;
  final String tripName;

  @override
  State<_TaxLimitDashboard> createState() => _TaxLimitDashboardState();
}

class _TaxItem {
  final double usdValue;
  final double taxRate;
  _TaxItem(this.usdValue, this.taxRate);
}

class _TaxLimitDashboardState extends State<_TaxLimitDashboard> {
  bool _isUsLimit = false;

  @override
  Widget build(BuildContext context) {
    final List<_TaxItem> items = [];
    final usdRate = widget.latestRates['USD']?.rate;

    for (final p in widget.purchases) {
      if (!p.isCustomsTarget) continue;
      if (p.category == '쇼핑' &&
          p.subCategory != null &&
          p.subCategory!.contains('별도면세')) {
        continue;
      }

      double amount = p.localAmount;
      if (p.isTaxFree) {
        if (p.taxFreeAmount != null) {
          amount -= p.taxFreeAmount!;
        } else {
          // If checked as tax-free but exact amount unknown, automatically assume 8% refund
          amount = amount * 0.92;
        }
      }
      if (amount <= 0) continue;

      double usdValue = 0.0;
      if (p.localCurrency.toUpperCase() == 'USD') {
        usdValue = amount;
      } else if (usdRate != null && usdRate > 0) {
        final curRate = widget.latestRates[p.localCurrency.toUpperCase()]?.rate;
        if (curRate != null) {
          usdValue = (amount * curRate) / usdRate;
        }
      }
      if (usdValue <= 0) continue;

      double taxRate = 0.15;
      if (p.category == '쇼핑' && p.subCategory != null) {
        if (p.subCategory!.contains('25%'))
          taxRate = 0.25;
        else if (p.subCategory!.contains('20%'))
          taxRate = 0.20;
        else if (p.subCategory!.contains('10%'))
          taxRate = 0.10;
        else if (p.subCategory!.contains('0%'))
          taxRate = 0.0;
      }

      items.add(_TaxItem(usdValue, taxRate));
    }

    items.sort((a, b) => b.taxRate.compareTo(a.taxRate));

    double totalUsd = 0.0;
    double limitRemaining = _isUsLimit ? 200.0 : 150.0;
    double expectedTaxUsd = 0.0;

    for (final item in items) {
      totalUsd += item.usdValue;
      if (limitRemaining >= item.usdValue) {
        limitRemaining -= item.usdValue;
      } else if (limitRemaining > 0) {
        final taxableUsd = item.usdValue - limitRemaining;
        expectedTaxUsd += taxableUsd * item.taxRate;
        limitRemaining = 0.0;
      } else {
        expectedTaxUsd += item.usdValue * item.taxRate;
      }
    }

    final limitUsd = _isUsLimit ? 200.0 : 150.0;
    final progress = (totalUsd / limitUsd).clamp(0.0, 1.0);
    final expectedTaxKrw = (expectedTaxUsd * (usdRate ?? 1350.0)).round();

    Color progressColor = const Color(0xFF4EC9E1); // Blue default
    if (progress >= 1.0) {
      progressColor = const Color(0xFFFF6B6B); // Coral for over
    } else if (progress >= 0.8) {
      progressColor = const Color(0xFFFFC85E); // Yellow for warning
    }

    final money = NumberFormat('#,##0', 'ko_KR');
    final moneyUsd = NumberFormat('#,##0.00', 'en_US');

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color:
              progress >= 1.0
                  ? const Color(0xFFFF6B6B).withOpacity(0.5)
                  : Colors.transparent,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color:
                progress >= 1.0
                    ? const Color(0xFFFF6B6B).withOpacity(0.15)
                    : Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '관세 대상 지출 (${widget.tripName})',
                style: GoogleFonts.notoSansKr(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: const Color(0xFF555555),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '(미국발 \$200)',
                    style: GoogleFonts.notoSansKr(
                      fontSize: 11,
                      color: const Color(0xFF888888),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    height: 20,
                    width: 32,
                    child: FittedBox(
                      fit: BoxFit.fill,
                      child: Switch(
                        value: _isUsLimit,
                        onChanged: (v) => setState(() => _isUsLimit = v),
                        activeColor: const Color(0xFF4EC9E1),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '\$ ${moneyUsd.format(totalUsd)}',
                style: GoogleFonts.notoSansKr(
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  color:
                      progress >= 1.0
                          ? const Color(0xFFFF6B6B)
                          : const Color(0xFF333333),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '/ \$${limitUsd.toInt()} USD',
                style: GoogleFonts.notoSansKr(
                  color: const Color(0xFFAAAAAA),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: const Color(0xFFF5F5F5),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              minHeight: 10,
            ),
          ),
          if (progress >= 1.0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0EE),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: Color(0xFFFF6B6B),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '초과분 예상 관세: 약 ${money.format(expectedTaxKrw)}원 (카테고리별 세율 자동 적용)',
                      style: GoogleFonts.notoSansKr(
                        color: const Color(0xFFFF6B6B),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
