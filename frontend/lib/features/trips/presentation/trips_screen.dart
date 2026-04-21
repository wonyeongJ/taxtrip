import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:postgrest/postgrest.dart';

import '../../exchange/data/exchange_rates_repository.dart';
import '../../exchange/data/exchange_records_repository.dart';
import '../../exchange/models/exchange_rate.dart';
import '../../exchange/models/exchange_record.dart';
import '../../purchases/data/purchases_repository.dart';
import '../../purchases/models/purchase_record.dart';
import '../data/trips_repository.dart';
import '../models/travel_trip.dart';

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

  Color _weekdayHeaderColor(int index, BuildContext context) {
    if (index == 0) return Colors.red.shade600;
    if (index == 6) return Colors.blue.shade600;
    return Theme.of(context).colorScheme.onSurface;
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
    final colors = [
      Colors.indigo,
      Colors.blue,
      Colors.teal,
      Colors.green,
      Colors.orange,
      Colors.deepOrange,
      Colors.purple,
      Colors.brown,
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

  Future<void> _openTripSummarySheet(_CalendarData data) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (ctx) => _TripSummarySheet(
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
                      DateFormat('yyyy년 M월 d일 (E)', 'ko').format(day),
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
                        final tripName = tripById[p.tripId]?.name ?? '여행 미확인';
                        final krw = _purchaseKrw(
                          purchase: p,
                          exchanges: exchanges,
                          latestRates: latestRates,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            '• [$tripName] ${p.itemName}  ${money.format(p.localAmount)} ${p.localCurrency}'
                            '${krw == null ? '' : '  (약 ${money.format(krw)} KRW)'}'
                            ' (${p.category})',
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
        title: Text(widget.appBarTitle),
        actions: widget.appBarActions,
      ),
      drawer: FutureBuilder<_CalendarData>(
        future: _future,
        builder: (context, snapshot) {
          final data = snapshot.data ?? const _CalendarData();
          return Drawer(
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  const ListTile(title: Text('메뉴')),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.calendar_month),
                    title: const Text('캘린더'),
                    onTap: () => Navigator.pop(context),
                  ),
                  ListTile(
                    leading: const Icon(Icons.currency_exchange),
                    title: const Text('환전 등록'),
                    onTap: () async {
                      Navigator.pop(context);
                      await _openExchangeRegisterSheet(data.trips);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.summarize_outlined),
                    title: const Text('여행 요약'),
                    onTap: () async {
                      Navigator.pop(context);
                      await _openTripSummarySheet(data);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
      body: FutureBuilder<_CalendarData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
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
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 8,
                  spacing: 8,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _tripFilter,
                          items: [
                            const DropdownMenuItem(
                              value: 'all',
                              child: Text('전체 여행'),
                            ),
                            ...data.trips.map(
                              (t) => DropdownMenuItem(
                                value: t.id,
                                child: Text(t.name),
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
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: () => _changeMonth(-1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text(
                          DateFormat('yyyy년 M월', 'ko').format(_visibleMonth),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        IconButton(
                          onPressed: () => _changeMonth(1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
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
                                style: Theme.of(
                                  context,
                                ).textTheme.labelLarge?.copyWith(
                                  color: _weekdayHeaderColor(
                                    entry.key,
                                    context,
                                  ),
                                  fontWeight: FontWeight.w700,
                                  fontSize: compact ? 12 : null,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                ),
              ),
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
            icon: const Icon(Icons.add),
            label: const Text('등록'),
          );
        },
      ),
    );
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

            Color? bg;
            if (!inMonth) {
              bg = Theme.of(
                context,
              ).colorScheme.surfaceContainerHighest.withOpacity(0.3);
            } else if (isSelected) {
              bg = Theme.of(
                context,
              ).colorScheme.primaryContainer.withOpacity(0.45);
            } else if (d.weekday == DateTime.sunday) {
              bg = Colors.red.withOpacity(0.08);
            } else if (d.weekday == DateTime.saturday) {
              bg = Colors.blue.withOpacity(0.08);
            }

            Color? dayColor;
            if (!inMonth) {
              dayColor = Theme.of(context).disabledColor;
            } else if (d.weekday == DateTime.sunday) {
              dayColor = Colors.red.shade600;
            } else if (d.weekday == DateTime.saturday) {
              dayColor = Colors.blue.shade600;
            }

            return InkWell(
              onTap: () => onDayTap(day),
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  narrow ? 2 : 4,
                  3,
                  narrow ? 2 : 4,
                  2,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  border: Border.all(
                    color:
                        isSelected || isToday
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(
                              context,
                            ).colorScheme.outlineVariant.withOpacity(0.55),
                    width: isSelected || isToday ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: Text(
                        '${d.day}',
                        style: TextStyle(
                          fontSize: narrow ? 11 : 12,
                          fontWeight:
                              isToday ? FontWeight.w700 : FontWeight.w400,
                          color: dayColor,
                        ),
                      ),
                    ),
                    if (isToday)
                      Padding(
                        padding: const EdgeInsets.only(left: 2),
                        child: Text(
                          'TODAY',
                          style: Theme.of(
                            context,
                          ).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: narrow ? 9 : null,
                          ),
                        ),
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
                          color: Colors.blue.shade700,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          narrow ? p.itemName : '$tripName · ${p.itemName}',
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
                      Padding(
                        padding: const EdgeInsets.only(left: 2),
                        child: Text(
                          '+${dayTrips.length + dayPurchases.length - (tripChipLimit + purchaseChipLimit)}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(fontSize: narrow ? 10 : null),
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
  final _repo = PurchasesRepository();

  late String _tripId;
  String _currency = 'USD';
  String _category = '쇼핑';
  late DateTime _purchaseDate;
  bool _busy = false;
  String? _error;

  static const _categories = ['쇼핑', '식비', '교통', '숙박', '기타'];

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

    try {
      await _repo.create(
        tripId: _tripId,
        itemName: item,
        localCurrency: _currency,
        localAmount: value,
        category: _category,
        purchaseDate: _purchaseDate,
        memo: _memo.text.trim().isEmpty ? null : _memo.text.trim(),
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
                labelText: '카테고리',
                border: OutlineInputBorder(),
              ),
              items:
                  _categories
                      .map(
                        (c) =>
                            DropdownMenuItem<String>(value: c, child: Text(c)),
                      )
                      .toList(),
              onChanged: (v) => setState(() => _category = v ?? '쇼핑'),
            ),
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
        _error = '원화 금액을 숫자로 입력해 주세요.';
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

class _TripSummarySheet extends StatelessWidget {
  const _TripSummarySheet({
    required this.data,
    required this.krwForPurchase,
    this.latestRates,
  });

  final _CalendarData data;
  final double? Function(PurchaseRecord) krwForPurchase;
  final Map<String, ExchangeRateSnapshot>? latestRates;

  static String _getCountryName(String currency) {
    final countryMap = {
      'USD': '미국',
      'JPY': '일본',
      'EUR': '유럽',
      'CNY': '중국',
      'GBP': '영국',
      'THB': '태국',
      'VND': '베트남',
      'SGD': '싱가포르',
    };
    return countryMap[currency] ?? currency;
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat('#,##0.00', 'en_US');
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('여행 요약', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            ...data.trips.map((trip) {
              final tripPurchases =
                  data.purchases.where((p) => p.tripId == trip.id).toList();
              final tripExchanges =
                  data.exchanges.where((e) => e.tripId == trip.id).toList();

              final localTotals = <String, double>{};
              for (final p in tripPurchases) {
                localTotals[p.localCurrency] =
                    (localTotals[p.localCurrency] ?? 0) + p.localAmount;
              }

              final krwTotal = tripPurchases.fold<double>(0, (acc, p) {
                final v = krwForPurchase(p);
                return acc + (v ?? 0);
              });

              final exchangedForeign = <String, double>{};
              for (final e in tripExchanges) {
                exchangedForeign[e.foreignCurrency] =
                    (exchangedForeign[e.foreignCurrency] ?? 0) +
                    e.foreignAmount;
              }
              final spentForeign = <String, double>{};
              for (final p in tripPurchases) {
                spentForeign[p.localCurrency] =
                    (spentForeign[p.localCurrency] ?? 0) + p.localAmount;
              }

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trip.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${DateFormat('yyyy.MM.dd').format(trip.startDate)} ~ ${DateFormat('yyyy.MM.dd').format(trip.endDate)}',
                      ),
                      const SizedBox(height: 10),
                      Text('총 지출(원화 환산): ${money.format(krwTotal)} KRW'),
                      const SizedBox(height: 8),
                      if (localTotals.isNotEmpty) ...[
                        Text(
                          '통화별 지출',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 4),
                        ...localTotals.entries.map(
                          (e) => Text('- ${e.key}: ${money.format(e.value)}'),
                        ),
                      ],
                      if (exchangedForeign.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          '나의 환전 정보',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 4),
                        ...exchangedForeign.entries.map((e) {
                          final spent = spentForeign[e.key] ?? 0;
                          final remain = e.value - spent;
                          return Text(
                            '- ${e.key}: 환전 ${money.format(e.value)} / 지출 ${money.format(spent)} / 잔액 ${money.format(remain)}',
                          );
                        }),
                        const SizedBox(height: 8),
                        Text(
                          '나의 평균환전 / 현재 환율',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 4),
                        ...exchangedForeign.keys.map((currency) {
                          final exForCurrency =
                              tripExchanges
                                  .where((x) => x.foreignCurrency == currency)
                                  .toList();
                          final sumKrw = exForCurrency.fold<double>(
                            0,
                            (a, b) => a + b.krwAmount,
                          );
                          final sumForeign = exForCurrency.fold<double>(
                            0,
                            (a, b) => a + b.foreignAmount,
                          );
                          final avgRate =
                              sumForeign > 0 ? sumKrw / sumForeign : null;
                          final nowRate = data.latestRates[currency]?.rate;
                          if (avgRate == null || nowRate == null) {
                            return const Text(
                              '- 환율 비교: 데이터 부족',
                              style: TextStyle(fontSize: 12),
                            );
                          }

                          final unit =
                              _TripsScreenState._currencyUnits[currency
                                  .toUpperCase()] ??
                              1;
                          // Simple string formatting to avoid NumberFormat issues
                          final displayAvg = avgRate * unit;
                          // For display, use the rate directly as stored in DB
                          final displayNow = nowRate;

                          // For percentage calculation, use display rates for consistent units
                          final dbUnit =
                              _TripsScreenState._currencyUnits[currency
                                  .toUpperCase()] ??
                              1;
                          final displayAvgRate = avgRate * dbUnit;

                          final diffPct =
                              ((displayNow - displayAvgRate) / displayAvgRate) *
                              100;
                          final sign = diffPct >= 0 ? '+' : '';
                          return ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 300),
                            child: Text(
                              '- $currency ${unit == 100 ? "(100단위) " : ""}나의 평균환전 ${money.format(displayAvg)} / 현재 환율 ${money.format(displayNow)} (${sign}${diffPct.toStringAsFixed(2)}%)',
                              style: Theme.of(context).textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 2,
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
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
