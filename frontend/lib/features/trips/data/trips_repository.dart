import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:taxtrip_app/features/trips/models/travel_trip.dart';

class TripsRepository {
  TripsRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<TravelTrip>> listMyTrips() async {
    final rows = await _client
        .from('travel_trips')
        .select()
        .order('start_date', ascending: false);
    return (rows as List<dynamic>)
        .map((e) => TravelTrip.fromRow(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<TravelTrip> create({
    required String name,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) {
      throw StateError('로그인이 필요합니다.');
    }

    final row = await _client
        .from('travel_trips')
        .insert({
          'user_id': uid,
          'name': name,
          'start_date': _dateOnly(startDate),
          'end_date': _dateOnly(endDate),
        })
        .select()
        .single();

    return TravelTrip.fromRow(Map<String, dynamic>.from(row));
  }

  Future<void> delete(String id) async {
    await _client.from('travel_trips').delete().eq('id', id);
  }

  static String _dateOnly(DateTime d) {
    final x = DateTime(d.year, d.month, d.day);
    return x.toIso8601String().split('T').first;
  }
}
