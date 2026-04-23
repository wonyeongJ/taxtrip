import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:taxtrip_app/features/exchange/models/exchange_record.dart';

class ExchangeRecordsRepository {
  ExchangeRecordsRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<ExchangeRecord>> listForTrips(List<String> tripIds) async {
    if (tripIds.isEmpty) return const [];
    final rows = await _client
        .from('exchange_records')
        .select()
        .order('record_date', ascending: false)
        .order('created_at', ascending: false);
    final all = (rows as List<dynamic>)
        .map((e) => ExchangeRecord.fromRow(Map<String, dynamic>.from(e as Map)))
        .toList();
    return all.where((e) => e.tripId == null || tripIds.contains(e.tripId)).toList();
  }

  Future<ExchangeRecord> create({
    required String tripId,
    required DateTime recordDate,
    required String foreignCurrency,
    required double exchangeRate,
    required double krwAmount,
    String? note,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('로그인이 필요합니다.');

    final row = await _client
        .from('exchange_records')
        .insert({
          'user_id': uid,
          'trip_id': tripId,
          'record_date': recordDate.toIso8601String().split('T').first,
          'foreign_currency': foreignCurrency.toUpperCase().trim(),
          'exchange_rate': exchangeRate,
          'krw_amount': krwAmount,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        })
        .select()
        .single();

    return ExchangeRecord.fromRow(Map<String, dynamic>.from(row));
  }
}
