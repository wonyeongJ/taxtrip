import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:taxtrip_app/features/exchange/data/exchange_records_repository.dart';
import 'package:taxtrip_app/features/trips/models/travel_trip.dart';

class AddExchangeSheet extends StatefulWidget {
  const AddExchangeSheet({
    required this.trips,
    required this.initialDate,
    super.key,
  });

  final List<TravelTrip> trips;
  final DateTime initialDate;

  @override
  State<AddExchangeSheet> createState() => AddExchangeSheetState();
}

class AddExchangeSheetState extends State<AddExchangeSheet> {
  final _rate = TextEditingController();
  final _krw = TextEditingController();
  final _note = TextEditingController();
  final _repo = ExchangeRecordsRepository();

  late String _tripId;
  String _currency = 'USD';
  late DateTime _recordDate;
  bool _busy = false;
  String? _error;

  static const _currencyUnits = {
    'JPY': 100,
    'VND': 100,
    'IDR': 100,
  };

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

    final unit = _currencyUnits[_currency.toUpperCase()] ?? 1;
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
                          _currencyUnits[_currency.toUpperCase()] == 100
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
