class ExchangeRateSnapshot {
  const ExchangeRateSnapshot({
    required this.targetCurrency,
    required this.baseCurrency,
    required this.rate,
    required this.fetchedAt,
  });

  final String targetCurrency;
  final String baseCurrency;
  final double rate;
  final DateTime fetchedAt;

  factory ExchangeRateSnapshot.fromRow(Map<String, dynamic> row) {
    return ExchangeRateSnapshot(
      targetCurrency: (row['target_currency'] as String).trim().toUpperCase(),
      baseCurrency: (row['base_currency'] as String).trim().toUpperCase(),
      rate: (row['rate'] as num).toDouble(),
      fetchedAt: DateTime.parse(row['fetched_at'] as String),
    );
  }
}
