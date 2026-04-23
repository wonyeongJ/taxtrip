import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:taxtrip_app/features/purchases/models/purchase_record.dart';

class PurchasesRepository {
  PurchasesRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<PurchaseRecord>> listForTrip(String tripId) async {
    final rows = await _client
        .from('purchase_records')
        .select()
        .eq('trip_id', tripId)
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => PurchaseRecord.fromRow(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<PurchaseRecord>> listForTrips(List<String> tripIds) async {
    if (tripIds.isEmpty) return const [];
    final rows = await _client
        .from('purchase_records')
        .select()
        .inFilter('trip_id', tripIds)
        .order('purchase_date', ascending: false)
        .order('created_at', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => PurchaseRecord.fromRow(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<PurchaseRecord> create({
    required String tripId,
    required String itemName,
    required String localCurrency,
    required double localAmount,
    required String category,
    DateTime? purchaseDate,
    String? memo,
    bool isTaxFree = false,
    double? taxFreeAmount,
    bool isCustomsTarget = true,
    String? subCategory,
  }) async {
    final cur = localCurrency.toUpperCase().trim();
    final cur3 = cur.length >= 3 ? cur.substring(0, 3) : cur;
    if (cur3.length != 3) {
      throw ArgumentError('통화 코드는 3글자여야 합니다. (예: USD)');
    }

    final payload = <String, dynamic>{
      'trip_id': tripId,
      'item_name': itemName,
      'local_currency': cur3,
      'local_amount': localAmount,
      'category': category,
      'is_tax_free': isTaxFree,
      'is_customs_target': isCustomsTarget,
      if (memo != null && memo.isNotEmpty) 'memo': memo,
      if (taxFreeAmount != null) 'tax_free_amount': taxFreeAmount,
      if (subCategory != null) 'sub_category': subCategory,
    };

    if (purchaseDate != null) {
      payload['purchase_date'] =
          DateTime(purchaseDate.year, purchaseDate.month, purchaseDate.day)
              .toIso8601String()
              .split('T')
              .first;
    }

    final row = await _client
        .from('purchase_records')
        .insert(payload)
        .select()
        .single();

    return PurchaseRecord.fromRow(Map<String, dynamic>.from(row));
  }
}
