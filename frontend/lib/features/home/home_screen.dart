import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:taxtrip_app/core/config/env.dart';
import 'package:taxtrip_app/features/exchange/data/exchange_rates_repository.dart';
import 'package:taxtrip_app/features/trips/presentation/trips_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _callingApi = false;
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

  Future<void> _callBackendMe() async {
    if (_callingApi) return;

    if (Env.apiBaseUrl.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('API_BASE_URL이 비어 있습니다.')));
      return;
    }

    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('세션이 없습니다. 다시 로그인해 주세요.')));
      return;
    }

    setState(() => _callingApi = true);

    try {
      final uri = Uri.parse('${Env.apiBaseUrl}/me');
      final res = await http.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      );
      final body = utf8.decode(res.bodyBytes);
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('/me ${res.statusCode}')));

      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder:
            (ctx) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FastAPI /me 응답',
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    SelectableText(body),
                  ],
                ),
              ),
            ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('요청 실패: $e')));
    } finally {
      if (mounted) setState(() => _callingApi = false);
    }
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
          onPressed: _callingApi ? null : _callBackendMe,
          icon: const Icon(Icons.cloud_outlined, size: 20),
          tooltip: 'API 테스트',
        ),
        IconButton(
          onPressed: _signOut,
          icon: const Icon(Icons.logout),
          tooltip: '로그아웃',
        ),
      ],
    );
  }
}
