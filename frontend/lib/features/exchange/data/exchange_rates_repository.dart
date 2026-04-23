import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:taxtrip_app/features/exchange/models/exchange_rate.dart';

class ExchangeRatesRepository {
  ExchangeRatesRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<Map<String, ExchangeRateSnapshot>> latestForCurrencies(
    Set<String> targetCurrencies,
  ) async {
    if (targetCurrencies.isEmpty) return const {};

    final map = <String, ExchangeRateSnapshot>{};
    for (final currency in targetCurrencies) {
      try {
        final row =
            await _client
                .from('realtime_exchange_rates')
                .select()
                .eq('base_currency', 'KRW')
                .eq('target_currency', currency.toUpperCase())
                .order('fetched_at', ascending: false)
                .limit(1)
                .maybeSingle();
        if (row == null) continue;
        final rate = ExchangeRateSnapshot.fromRow(
          Map<String, dynamic>.from(row),
        );
        map[currency.toUpperCase()] = rate;
      } catch (_) {
        // exchange_rates table might not be migrated yet.
      }
    }
    return map;
  }
}
