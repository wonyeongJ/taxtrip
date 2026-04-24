import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:taxtrip_app/features/exchange/data/exchange_rates_repository.dart';
import 'package:taxtrip_app/features/exchange/data/exchange_records_repository.dart';
import 'package:taxtrip_app/features/exchange/models/exchange_rate.dart';
import 'package:taxtrip_app/features/exchange/models/exchange_record.dart';
import 'package:taxtrip_app/features/purchases/data/purchases_repository.dart';
import 'package:taxtrip_app/features/purchases/models/purchase_record.dart';
import 'package:taxtrip_app/features/trips/data/trips_repository.dart';
import 'package:taxtrip_app/features/trips/models/travel_trip.dart';
import 'package:taxtrip_app/features/trips/widgets/tax_limit_dashboard.dart';
import 'package:taxtrip_app/features/trips/widgets/trip_analysis_dashboard.dart';
import 'package:taxtrip_app/features/trips/widgets/add_trip_sheet.dart';
import 'package:taxtrip_app/features/trips/widgets/add_exchange_sheet.dart';
import 'package:taxtrip_app/features/trips/widgets/add_purchase_global_sheet.dart';
import 'package:taxtrip_app/features/trips/widgets/unified_calendar.dart';
import 'package:taxtrip_app/features/trips/widgets/drawer_tile.dart';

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

class _TripsScreenState extends State<TripsScreen> {
  final _tripsRepo = TripsRepository();
  final _purchasesRepo = PurchasesRepository();
  final _exchangeRecordsRepo = ExchangeRecordsRepository();
  final _exchangeRatesRepo = ExchangeRatesRepository();

  late Future<CalendarData> _future;
  late DateTime _visibleMonth;
  DateTime _selectedDate = DateTime.now();
  String _tripFilter = 'all';
  bool _isLoading = true;

  static const _weekdayLabels = ['일', '월', '화', '수', '목', '금', '토'];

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

  Future<CalendarData> _load() async {
    setState(() => _isLoading = true);
    try {
      final trips = await _tripsRepo.listMyTrips();
      final results = await Future.wait([
        _purchasesRepo.listForTrips(trips.map((e) => e.id).toList()),
        _exchangeRecordsRepo.listForTrips(trips.map((e) => e.id).toList()),
      ]);
      final purchases = results[0] as List<PurchaseRecord>;
      final exchanges = results[1] as List<ExchangeRecord>;
      final currencies = <String>{
        'USD',
        ...purchases.map((e) => e.localCurrency.toUpperCase()),
        ...exchanges.map((e) => e.foreignCurrency.toUpperCase()),
      };
      final latestRates = await _exchangeRatesRepo.latestForCurrencies(
        currencies,
      );
      return CalendarData(
        trips: trips,
        purchases: purchases,
        exchanges: exchanges,
        latestRates: latestRates,
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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
            child: AddExchangeSheet(trips: trips, initialDate: _selectedDate),
          ),
    );
    if (created == true) _reload();
  }

  Future<void> _openTripAnalysisDashboard(CalendarData data) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (ctx) => TripAnalysisDashboard(
            data: CalendarData(
              trips: data.trips,
              purchases: data.purchases,
              exchanges: data.exchanges,
              latestRates: data.latestRates,
            ),
            krwForPurchase:
                (p) => _purchaseKrw(
                  purchase: p,
                  exchanges: data.exchanges,
                  latestRates: data.latestRates,
                ),
            latestRates: data.latestRates,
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
              child: const AddTripSheet(),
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
              child: AddPurchaseGlobalSheet(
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
      drawer: FutureBuilder<CalendarData>(
        future: _future,
        builder: (context, snapshot) {
          final data = snapshot.data ?? const CalendarData();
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
                      DrawerTile(
                        icon: Icons.calendar_month_rounded,
                        label: '캘린더',
                        onTap: () => Navigator.pop(context),
                      ),
                      DrawerTile(
                        icon: Icons.currency_exchange_rounded,
                        label: '환전 등록',
                        onTap: () async {
                          Navigator.pop(context);
                          await _openExchangeRegisterSheet(data.trips);
                        },
                      ),
                      DrawerTile(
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
      body: FutureBuilder<CalendarData>(
        future: _future,
        builder: (context, snapshot) {
          if (_isLoading ||
              snapshot.connectionState == ConnectionState.waiting) {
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
              snapshot.data ?? const CalendarData(trips: [], purchases: []);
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
              TaxLimitDashboard(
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
                child: UnifiedCalendar(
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
      floatingActionButton: FutureBuilder<CalendarData>(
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
