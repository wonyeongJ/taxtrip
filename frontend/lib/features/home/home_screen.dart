import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:taxtrip_app/features/exchange/data/exchange_rates_repository.dart';
import 'package:taxtrip_app/features/trips/presentation/trips_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ExchangeRatesRepository _exchangeRepo = ExchangeRatesRepository();
  Map<String, dynamic> _latestRates = {};
  bool _loadingRates = false;

  @override
  void initState() {
    super.initState();
    _loadExchangeRates();
  }

  Future<void> _loadExchangeRates() async {
    setState(() => _loadingRates = true);

    try {
      // 주요 여행지 통화
      final currencies = {
        'USD',
        'JPY',
        'EUR',
        'CNY',
        'GBP',
        'THB',
        'VND',
        'SGD',
      };
      final rates = await _exchangeRepo.latestForCurrencies(currencies);
      setState(() => _latestRates = rates);
    } catch (e) {
      print('환율 로딩 실패: $e');
    } finally {
      setState(() => _loadingRates = false);
    }
  }

  String _getCountryName(String currency) {
    final countryMap = {
      'USD': '미국',
      'JPY': '일본',
      'EUR': '유럽',
      'CNY': '중국',
      'GBP': '영국',
      'THB': '태국',
      'VND': '베트남',
      'SGD': '싱가포르',
    };
    return countryMap[currency] ?? currency;
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return TripsScreen(
      appBarTitle: 'TaxTrip',
      appBarActions: [
        IconButton(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          tooltip: '로그아웃',
        ),
      ],
    );
  }
}
