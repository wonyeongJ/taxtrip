import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import 'package:taxtrip_app/features/exchange/models/exchange_rate.dart';
import 'package:taxtrip_app/features/purchases/models/purchase_record.dart';

class TaxLimitDashboard extends StatefulWidget {
  const TaxLimitDashboard({
    required this.purchases,
    required this.latestRates,
    required this.tripName,
    super.key,
  });

  final List<PurchaseRecord> purchases;
  final Map<String, ExchangeRateSnapshot> latestRates;
  final String tripName;

  @override
  State<TaxLimitDashboard> createState() => _TaxLimitDashboardState();
}

class _TaxItem {
  final double usdValue;
  final double taxRate;
  _TaxItem(this.usdValue, this.taxRate);
}

class _TaxLimitDashboardState extends State<TaxLimitDashboard> {
  bool _isUsLimit = false;

  @override
  Widget build(BuildContext context) {
    final List<_TaxItem> items = [];
    final usdRate = widget.latestRates['USD']?.rate;

    for (final p in widget.purchases) {
      if (!p.isCustomsTarget) continue;
      if (p.category == '쇼핑' &&
          p.subCategory != null &&
          p.subCategory!.contains('별도면세')) {
        continue;
      }

      double amount = p.localAmount;
      if (p.isTaxFree) {
        if (p.taxFreeAmount != null) {
          amount -= p.taxFreeAmount!;
        } else {
          // If checked as tax-free but exact amount unknown, automatically assume 8% refund
          amount = amount * 0.92;
        }
      }
      if (amount <= 0) continue;

      double usdValue = 0.0;
      if (p.localCurrency.toUpperCase() == 'USD') {
        usdValue = amount;
      } else if (usdRate != null && usdRate > 0) {
        final curRate = widget.latestRates[p.localCurrency.toUpperCase()]?.rate;
        if (curRate != null) {
          usdValue = (amount * curRate) / usdRate;
        }
      }
      if (usdValue <= 0) continue;

      double taxRate = 0.15;
      if (p.category == '쇼핑' && p.subCategory != null) {
        if (p.subCategory!.contains('25%'))
          taxRate = 0.25;
        else if (p.subCategory!.contains('20%'))
          taxRate = 0.20;
        else if (p.subCategory!.contains('10%'))
          taxRate = 0.10;
        else if (p.subCategory!.contains('0%'))
          taxRate = 0.0;
      }

      items.add(_TaxItem(usdValue, taxRate));
    }

    items.sort((a, b) => b.taxRate.compareTo(a.taxRate));

    double totalUsd = 0.0;
    double limitRemaining = _isUsLimit ? 200.0 : 150.0;
    double expectedTaxUsd = 0.0;

    for (final item in items) {
      totalUsd += item.usdValue;
      if (limitRemaining >= item.usdValue) {
        limitRemaining -= item.usdValue;
      } else if (limitRemaining > 0) {
        final taxableUsd = item.usdValue - limitRemaining;
        expectedTaxUsd += taxableUsd * item.taxRate;
        limitRemaining = 0.0;
      } else {
        expectedTaxUsd += item.usdValue * item.taxRate;
      }
    }

    final limitUsd = _isUsLimit ? 200.0 : 150.0;
    final progress = (totalUsd / limitUsd).clamp(0.0, 1.0);
    final expectedTaxKrw = (expectedTaxUsd * (usdRate ?? 1350.0)).round();

    Color progressColor = const Color(0xFF4EC9E1); // Blue default
    if (progress >= 1.0) {
      progressColor = const Color(0xFFFF6B6B); // Coral for over
    } else if (progress >= 0.8) {
      progressColor = const Color(0xFFFFC85E); // Yellow for warning
    }

    final money = NumberFormat('#,##0', 'ko_KR');
    final moneyUsd = NumberFormat('#,##0.00', 'en_US');

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color:
              progress >= 1.0
                  ? const Color(0xFFFF6B6B).withOpacity(0.5)
                  : Colors.transparent,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color:
                progress >= 1.0
                    ? const Color(0xFFFF6B6B).withOpacity(0.15)
                    : Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '관세 대상 지출 (${widget.tripName})',
                style: GoogleFonts.notoSansKr(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: const Color(0xFF555555),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '(미국발 \$200)',
                    style: GoogleFonts.notoSansKr(
                      fontSize: 11,
                      color: const Color(0xFF888888),
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    height: 20,
                    width: 32,
                    child: FittedBox(
                      fit: BoxFit.fill,
                      child: Switch(
                        value: _isUsLimit,
                        onChanged: (v) => setState(() => _isUsLimit = v),
                        activeColor: const Color(0xFF4EC9E1),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '\$ ${moneyUsd.format(totalUsd)}',
                style: GoogleFonts.notoSansKr(
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  color:
                      progress >= 1.0
                          ? const Color(0xFFFF6B6B)
                          : const Color(0xFF333333),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '/ \$${limitUsd.toInt()} USD',
                style: GoogleFonts.notoSansKr(
                  color: const Color(0xFFAAAAAA),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: const Color(0xFFF5F5F5),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
              minHeight: 10,
            ),
          ),
          if (progress >= 1.0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0EE),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: Color(0xFFFF6B6B),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '초과분 예상 관세: 약 ${money.format(expectedTaxKrw)}원 (카테고리별 세율 자동 적용)',
                      style: GoogleFonts.notoSansKr(
                        color: const Color(0xFFFF6B6B),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
