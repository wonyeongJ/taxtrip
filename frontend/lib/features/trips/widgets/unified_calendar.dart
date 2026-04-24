import 'package:flutter/material.dart';

import 'package:taxtrip_app/features/purchases/models/purchase_record.dart';
import 'package:taxtrip_app/features/trips/models/travel_trip.dart';

class UnifiedCalendar extends StatelessWidget {
  const UnifiedCalendar({
    required this.month,
    required this.selectedDate,
    required this.trips,
    required this.purchases,
    required this.compact,
    required this.tripColor,
    required this.onDayTap,
    required this.tripById,
    super.key,
  });

  final DateTime month;
  final DateTime selectedDate;
  final List<TravelTrip> trips;
  final List<PurchaseRecord> purchases;
  final bool compact;
  final Color Function(String tripId) tripColor;
  final ValueChanged<DateTime> onDayTap;
  final Map<String, TravelTrip> tripById;

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month, 1);
    final startOffset = first.weekday % 7;
    final gridStart = first.subtract(Duration(days: startOffset));

    final purchaseByDate = <DateTime, List<PurchaseRecord>>{};
    for (final p in purchases) {
      if (p.purchaseDate == null) continue;
      final key = _dateOnly(p.purchaseDate!);
      purchaseByDate.putIfAbsent(key, () => []).add(p);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 760 || compact;
        final tripChipLimit = narrow ? 1 : 2;
        final purchaseChipLimit = narrow ? 1 : 2;
        final cellAspect = narrow ? 0.74 : 0.90;

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(narrow ? 6 : 12, 0, narrow ? 6 : 12, 12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: cellAspect,
            mainAxisSpacing: 1,
            crossAxisSpacing: 1,
          ),
          itemCount: 42,
          itemBuilder: (context, index) {
            final d = gridStart.add(Duration(days: index));
            final day = _dateOnly(d);

            final inMonth = d.month == month.month;
            final isSelected = _sameDate(day, _dateOnly(selectedDate));
            final now = DateTime.now();
            final isToday = _sameDate(
              day,
              DateTime(now.year, now.month, now.day),
            );

            final dayTrips =
                trips.where((t) {
                  final s = _dateOnly(t.startDate);
                  final e = _dateOnly(t.endDate);
                  return !day.isBefore(s) && !day.isAfter(e);
                }).toList();
            final dayPurchases =
                purchaseByDate[day] ?? const <PurchaseRecord>[];

            // 날짜 셀 배경색
            Color? bg;
            if (!inMonth) {
              bg = const Color(0xFFF5F5F5);
            } else if (isSelected) {
              bg = const Color(0xFFFF6B6B).withOpacity(0.12);
            } else if (isToday) {
              bg = const Color(0xFFFFF0EE);
            } else if (d.weekday == DateTime.sunday) {
              bg = const Color(0xFFFF6B6B).withOpacity(0.05);
            } else if (d.weekday == DateTime.saturday) {
              bg = const Color(0xFF4EC9E1).withOpacity(0.06);
            } else {
              bg = Colors.white;
            }

            // 날짜 숫자 색상
            Color dayColor;
            if (!inMonth) {
              dayColor = Colors.grey.shade400;
            } else if (d.weekday == DateTime.sunday) {
              dayColor = const Color(0xFFFF6B6B);
            } else if (d.weekday == DateTime.saturday) {
              dayColor = const Color(0xFF4EC9E1);
            } else {
              dayColor = const Color(0xFF333333);
            }

            return InkWell(
              onTap: () => onDayTap(day),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: EdgeInsets.fromLTRB(
                  narrow ? 2 : 4,
                  3,
                  narrow ? 2 : 4,
                  2,
                ),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(10),
                  border:
                      isSelected
                          ? Border.all(color: const Color(0xFFFF6B6B), width: 2)
                          : isToday
                          ? Border.all(
                            color: const Color(0xFFFF6B6B).withOpacity(0.5),
                            width: 1.5,
                          )
                          : Border.all(color: Colors.grey.shade200, width: 0.5),
                  boxShadow:
                      isSelected
                          ? [
                            BoxShadow(
                              color: const Color(0xFFFF6B6B).withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                          : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 날짜 숫자 + TODAY 배지
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (isToday)
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: narrow ? 3 : 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6B6B),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${d.day}',
                              style: TextStyle(
                                fontSize: narrow ? 10 : 12,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          )
                        else
                          Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: narrow ? 11 : 12,
                              fontWeight:
                                  isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                              color: dayColor,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    ...dayTrips
                        .take(tripChipLimit)
                        .map(
                          (t) => Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 2),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: tripColor(t.id),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              narrow ? t.name : '여행: ${t.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: narrow ? 9 : 10,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ...dayPurchases.take(purchaseChipLimit).map((p) {
                      final tripName = tripById[p.tripId]?.name ?? '';
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4EC9E1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          narrow ? p.itemName : '$tripName - ${p.itemName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: narrow ? 9 : 10,
                            color: Colors.white,
                          ),
                        ),
                      );
                    }),
                    if (dayTrips.length + dayPurchases.length >
                        tripChipLimit + purchaseChipLimit)
                      Text(
                        '+${dayTrips.length + dayPurchases.length - (tripChipLimit + purchaseChipLimit)}',
                        style: TextStyle(
                          fontSize: narrow ? 9 : 10,
                          color: const Color(0xFFFF6B6B),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
