import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:postgrest/postgrest.dart';

import 'package:taxtrip_app/features/purchases/data/purchases_repository.dart';
import 'package:taxtrip_app/features/purchases/models/purchase_record.dart';
import 'package:taxtrip_app/features/trips/models/travel_trip.dart';

class TripDetailScreen extends StatefulWidget {
  const TripDetailScreen({super.key, required this.trip});

  final TravelTrip trip;

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  final _repo = PurchasesRepository();
  late Future<List<PurchaseRecord>> _future;

  late DateTime _visibleMonth;
  DateTime? _selectedDate;
  String _categoryFilter = '전체';

  static const _weekdayLabels = ['일', '월', '화', '수', '목', '금', '토'];

  @override
  void initState() {
    super.initState();
    _future = _repo.listForTrip(widget.trip.id);
    _visibleMonth = DateTime(widget.trip.startDate.year, widget.trip.startDate.month, 1);
    _selectedDate = DateTime(widget.trip.startDate.year, widget.trip.startDate.month, widget.trip.startDate.day);
  }

  void _reload() {
    setState(() {
      _future = _repo.listForTrip(widget.trip.id);
    });
  }

  Future<void> _openAddPurchase() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: _AddPurchaseSheet(tripId: widget.trip.id),
      ),
    );
    if (ok == true) _reload();
  }

  void _changeMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta, 1);
      _selectedDate = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    });
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<PurchaseRecord> _itemsForDate(DateTime d, List<PurchaseRecord> all) {
    final day = _dateOnly(d);
    return all.where((e) => e.purchaseDate != null && _sameDate(_dateOnly(e.purchaseDate!), day)).toList();
  }

  List<PurchaseRecord> _filteredForCalendar(List<PurchaseRecord> all) {
    final byMonth = all.where((e) {
      final p = e.purchaseDate;
      return p != null && p.year == _visibleMonth.year && p.month == _visibleMonth.month;
    });

    if (_categoryFilter == '전체') {
      return byMonth.toList();
    }

    return byMonth.where((e) => e.category == _categoryFilter).toList();
  }

  List<String> _categories(List<PurchaseRecord> all) {
    final set = <String>{};
    for (final e in all) {
      set.add(e.category);
    }
    final list = set.toList()..sort();
    return ['전체', ...list];
  }

  Color _categoryChipColor(String category) {
    switch (category) {
      case '쇼핑':
        return Colors.blue;
      case '식비':
        return Colors.orange;
      case '교통':
        return Colors.green;
      case '숙박':
        return Colors.purple;
      default:
        return Colors.teal;
    }
  }

  List<_PurchaseListEntry> _buildEntries(List<PurchaseRecord> items) {
    final headerFormat = DateFormat('yyyy.MM.dd (E)', 'ko');
    final entries = <_PurchaseListEntry>[];

    String? lastKey;
    for (final p in items) {
      final key = p.purchaseDate == null
          ? '미지정'
          : DateTime(p.purchaseDate!.year, p.purchaseDate!.month, p.purchaseDate!.day)
              .toIso8601String();
      final headerLabel =
          p.purchaseDate == null ? '구매일 미지정' : headerFormat.format(p.purchaseDate!);

      if (lastKey != key) {
        entries.add(_PurchaseListEntry.header(headerLabel));
        lastKey = key;
      }
      entries.add(_PurchaseListEntry.item(p));
    }

    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final money = NumberFormat('#,##0.##');

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(title: Text(widget.trip.name)),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openAddPurchase,
          icon: const Icon(Icons.add_shopping_cart),
          label: const Text('지출 추가'),
        ),
        body: FutureBuilder<List<PurchaseRecord>>(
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

            final items = snapshot.data ?? [];
            final categories = _categories(items);
            final calendarItems = _filteredForCalendar(items);
            final selectedItems = _selectedDate == null
                ? const <PurchaseRecord>[]
                : _itemsForDate(_selectedDate!, calendarItems);

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _MiniCalendarBadge(date: widget.trip.startDate, label: '출발'),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Icon(Icons.arrow_forward),
                      ),
                      _MiniCalendarBadge(date: widget.trip.endDate, label: '도착'),
                    ],
                  ),
                ),
                const TabBar(
                  tabs: [
                    Tab(text: '목록'),
                    Tab(text: '달력'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _buildListTab(items, money),
                      Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                            child: Row(
                              children: [
                                IconButton(
                                  onPressed: () => _changeMonth(-1),
                                  icon: const Icon(Icons.chevron_left),
                                ),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      DateFormat('yyyy년 M월', 'ko').format(_visibleMonth),
                                      style: Theme.of(context).textTheme.titleMedium,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => _changeMonth(1),
                                  icon: const Icon(Icons.chevron_right),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: DropdownButton<String>(
                                value: categories.contains(_categoryFilter) ? _categoryFilter : '전체',
                                items: categories
                                    .map(
                                      (c) => DropdownMenuItem<String>(
                                        value: c,
                                        child: Text(c),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v == null) return;
                                  setState(() => _categoryFilter = v);
                                },
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                            child: _CategoryLegend(
                              categories: categories.where((c) => c != '전체').toList(),
                              categoryColor: _categoryChipColor,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              children: _weekdayLabels
                                  .map(
                                    (w) => Expanded(
                                      child: Text(
                                        w,
                                        textAlign: TextAlign.center,
                                        style: Theme.of(context).textTheme.labelLarge,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Expanded(
                            child: _MonthlyExpenseCalendar(
                              month: _visibleMonth,
                              tripStart: widget.trip.startDate,
                              tripEnd: widget.trip.endDate,
                              items: calendarItems,
                              selectedDate: _selectedDate,
                              onDayTap: (d) => setState(() => _selectedDate = d),
                              categoryColor: _categoryChipColor,
                            ),
                          ),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(
                                  color: Theme.of(context).colorScheme.outlineVariant,
                                ),
                              ),
                            ),
                            child: selectedItems.isEmpty
                                ? Text(
                                    _selectedDate == null
                                        ? '날짜를 선택해 주세요.'
                                        : '${DateFormat('M월 d일', 'ko').format(_selectedDate!)} 지출이 없습니다.',
                                  )
                                : Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        DateFormat('M월 d일 (E)', 'ko').format(_selectedDate!),
                                        style: Theme.of(context).textTheme.titleSmall,
                                      ),
                                      const SizedBox(height: 6),
                                      ...selectedItems.take(4).map(
                                            (p) => Padding(
                                              padding: const EdgeInsets.only(bottom: 4),
                                              child: Text(
                                                '• ${p.itemName}  ${money.format(p.localAmount)} ${p.localCurrency}',
                                              ),
                                            ),
                                          ),
                                      if (selectedItems.length > 4)
                                        Text('+ ${selectedItems.length - 4}건 더 있음'),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildListTab(List<PurchaseRecord> items, NumberFormat money) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          '지출 내역이 없습니다.\n아래 버튼으로 추가해 보세요.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
      );
    }

    final entries = _buildEntries(items);
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: entries.length,
        itemBuilder: (context, i) {
          final entry = entries[i];
          if (entry.isHeader) {
            return _DateSectionHeader(label: entry.headerLabel!);
          }

          final p = entry.record!;
          return ListTile(
            title: Text(p.itemName),
            subtitle: Text(p.category),
            trailing: Text(
              '${money.format(p.localAmount)} ${p.localCurrency}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          );
        },
      ),
    );
  }
}

class _MonthlyExpenseCalendar extends StatelessWidget {
  const _MonthlyExpenseCalendar({
    required this.month,
    required this.tripStart,
    required this.tripEnd,
    required this.items,
    required this.selectedDate,
    required this.onDayTap,
    required this.categoryColor,
  });

  final DateTime month;
  final DateTime tripStart;
  final DateTime tripEnd;
  final List<PurchaseRecord> items;
  final DateTime? selectedDate;
  final ValueChanged<DateTime> onDayTap;
  final Color Function(String) categoryColor;

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final startOffset = first.weekday % 7;
    final gridStart = first.subtract(Duration(days: startOffset));

    final byDate = <DateTime, List<PurchaseRecord>>{};
    for (final item in items) {
      final d = item.purchaseDate;
      if (d == null) continue;
      final key = _dateOnly(d);
      byDate.putIfAbsent(key, () => []).add(item);
    }

    final start = _dateOnly(tripStart);
    final end = _dateOnly(tripEnd);

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        childAspectRatio: 0.9,
        crossAxisSpacing: 1,
        mainAxisSpacing: 1,
      ),
      itemCount: 42,
      itemBuilder: (context, index) {
        final d = gridStart.add(Duration(days: index));
        final inMonth = d.month == month.month;
        final isWeekend = d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;
        final inTrip = !d.isBefore(start) && !d.isAfter(end);
        final isSelected = selectedDate != null && _sameDate(d, selectedDate!);
        final now = DateTime.now();
        final isToday = _sameDate(d, DateTime(now.year, now.month, now.day));
        final dayItems = byDate[_dateOnly(d)] ?? const <PurchaseRecord>[];

        Color? bg;
        if (!inMonth) {
          bg = Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.35);
        } else if (isSelected) {
          bg = Theme.of(context).colorScheme.primaryContainer.withOpacity(0.5);
        } else if (isWeekend) {
          bg = Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.22);
        } else if (inTrip) {
          bg = Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.2);
        }

        return InkWell(
          onTap: () => onDayTap(d),
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 2),
            decoration: BoxDecoration(
              color: bg,
              border: Border.all(
                color: isSelected || isToday
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outlineVariant.withOpacity(0.5),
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
                      fontSize: 12,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                      color: inMonth
                          ? (isWeekend
                              ? Theme.of(context).colorScheme.primary
                              : null)
                          : Theme.of(context).disabledColor,
                    ),
                  ),
                ),
                if (isToday)
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 2),
                    child: Text(
                      'TODAY',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                const SizedBox(height: 2),
                ...dayItems.take(3).map(
                      (e) => Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                        decoration: BoxDecoration(
                          color: categoryColor(e.category),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          e.itemName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10, color: Colors.white),
                        ),
                      ),
                    ),
                if (dayItems.length > 3)
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Text(
                      '+${dayItems.length - 3}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DateSectionHeader extends StatelessWidget {
  const _DateSectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          const Icon(Icons.calendar_month, size: 18),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}

class _PurchaseListEntry {
  const _PurchaseListEntry.header(this.headerLabel)
      : record = null,
        isHeader = true;

  const _PurchaseListEntry.item(this.record)
      : headerLabel = null,
        isHeader = false;

  final bool isHeader;
  final String? headerLabel;
  final PurchaseRecord? record;
}

class _MiniCalendarBadge extends StatelessWidget {
  const _MiniCalendarBadge({required this.date, required this.label});

  final DateTime date;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 4),
          Text(
            DateFormat.d().format(date),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Text(
            DateFormat('M월 E', 'ko').format(date),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _CategoryLegend extends StatelessWidget {
  const _CategoryLegend({
    required this.categories,
    required this.categoryColor,
  });

  final List<String> categories;
  final Color Function(String) categoryColor;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 10,
      runSpacing: 6,
      children: categories
          .map(
            (c) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: categoryColor(c),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 5),
                Text(c, style: Theme.of(context).textTheme.labelMedium),
              ],
            ),
          )
          .toList(),
    );
  }
}

class _AddPurchaseSheet extends StatefulWidget {
  const _AddPurchaseSheet({required this.tripId});

  final String tripId;

  @override
  State<_AddPurchaseSheet> createState() => _AddPurchaseSheetState();
}

class _AddPurchaseSheetState extends State<_AddPurchaseSheet> {
  final _item = TextEditingController();
  final _amount = TextEditingController();
  final _memo = TextEditingController();
  final _repo = PurchasesRepository();

  String _currency = 'USD';
  String _category = '쇼핑';
  DateTime? _purchaseDate;
  bool _busy = false;
  String? _error;

  static const _categories = ['쇼핑', '식비', '교통', '숙박', '기타'];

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
      initialDate: _purchaseDate ?? DateTime.now(),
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

    if (_item.text.trim().isEmpty) {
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
        tripId: widget.tripId,
        itemName: _item.text.trim(),
        localCurrency: _currency,
        localAmount: value,
        category: _category,
        purchaseDate: _purchaseDate,
        memo: _memo.text.trim().isEmpty ? null : _memo.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      setState(() => _error = e.message);
    } on ArgumentError catch (e) {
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
            Text('지출 추가', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _item,
              onChanged: (_) => setState(() {}),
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
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
              items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) => setState(() => _category = v ?? '쇼핑'),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('구매일 (선택)'),
              subtitle: Text(
                _purchaseDate == null ? '미지정' : _purchaseDate!.toString().split(' ').first,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_purchaseDate != null)
                    IconButton(
                      onPressed: () => setState(() => _purchaseDate = null),
                      icon: const Icon(Icons.clear),
                    ),
                  IconButton(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_month),
                  ),
                ],
              ),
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
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy || _item.text.trim().isEmpty ? null : _save,
              child: const Text('저장'),
            ),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
