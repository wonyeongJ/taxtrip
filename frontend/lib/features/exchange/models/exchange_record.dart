class ExchangeRecord {
  const ExchangeRecord({
    required this.id,
    required this.userId,
    required this.recordDate,
    required this.foreignCurrency,
    required this.exchangeRate,
    required this.krwAmount,
    this.tripId,
    this.note,
  });

  final String id;
  final String userId;
  final String? tripId;
  final DateTime recordDate;
  final String foreignCurrency;
  final double exchangeRate;
  final double krwAmount;
  final String? note;

  double get foreignAmount => exchangeRate == 0 ? 0 : krwAmount / exchangeRate;

  factory ExchangeRecord.fromRow(Map<String, dynamic> row) {
    return ExchangeRecord(
      id: row['id'] as String,
      userId: row['user_id'] as String,
      tripId: row['trip_id'] as String?,
      recordDate: DateTime.parse(row['record_date'] as String),
      foreignCurrency: (row['foreign_currency'] as String).trim().toUpperCase(),
      exchangeRate: (row['exchange_rate'] as num).toDouble(),
      krwAmount: (row['krw_amount'] as num).toDouble(),
      note: row['note'] as String?,
    );
  }
}
