class TravelTrip {
  const TravelTrip({
    required this.id,
    required this.userId,
    required this.name,
    required this.startDate,
    required this.endDate,
  });

  final String id;
  final String userId;
  final String name;
  final DateTime startDate;
  final DateTime endDate;

  factory TravelTrip.fromRow(Map<String, dynamic> row) {
    return TravelTrip(
      id: row['id'] as String,
      userId: row['user_id'] as String,
      name: row['name'] as String,
      startDate: DateTime.parse(row['start_date'] as String),
      endDate: DateTime.parse(row['end_date'] as String),
    );
  }
}
