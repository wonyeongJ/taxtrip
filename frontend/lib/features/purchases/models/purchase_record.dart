class PurchaseRecord {
  const PurchaseRecord({
    required this.id,
    required this.tripId,
    required this.itemName,
    required this.localCurrency,
    required this.localAmount,
    required this.category,
    this.purchaseDate,
    this.memo,
    this.isTaxFree = false,
    this.taxFreeAmount,
    this.isCustomsTarget = true,
    this.subCategory,
  });

  final String id;
  final String tripId;
  final String itemName;
  final String localCurrency;
  final double localAmount;
  final String category;
  final DateTime? purchaseDate;
  final String? memo;
  final bool isTaxFree;
  final double? taxFreeAmount;
  final bool isCustomsTarget;
  final String? subCategory;

  factory PurchaseRecord.fromRow(Map<String, dynamic> row) {
    return PurchaseRecord(
      id: row['id'] as String,
      tripId: row['trip_id'] as String,
      itemName: row['item_name'] as String,
      localCurrency: (row['local_currency'] as String).trim(),
      localAmount: (row['local_amount'] as num).toDouble(),
      category: row['category'] as String,
      purchaseDate: row['purchase_date'] != null
          ? DateTime.parse(row['purchase_date'] as String)
          : null,
      memo: row['memo'] as String?,
      isTaxFree: (row['is_tax_free'] as bool?) ?? false,
      taxFreeAmount: row['tax_free_amount'] != null
          ? (row['tax_free_amount'] as num).toDouble()
          : null,
      isCustomsTarget: (row['is_customs_target'] as bool?) ?? true,
      subCategory: row['sub_category'] as String?,
    );
  }
}
