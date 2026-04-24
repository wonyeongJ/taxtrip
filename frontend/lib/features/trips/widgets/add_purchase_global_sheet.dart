import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:postgrest/postgrest.dart';

import 'package:taxtrip_app/features/purchases/data/purchases_repository.dart';
import 'package:taxtrip_app/features/trips/models/travel_trip.dart';

class AddPurchaseGlobalSheet extends StatefulWidget {
  const AddPurchaseGlobalSheet({
    required this.trips,
    required this.initialDate,
    super.key,
  });

  final List<TravelTrip> trips;
  final DateTime initialDate;

  @override
  State<AddPurchaseGlobalSheet> createState() => AddPurchaseGlobalSheetState();
}

class AddPurchaseGlobalSheetState extends State<AddPurchaseGlobalSheet> {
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
                        _subCategories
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
