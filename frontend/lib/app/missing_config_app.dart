import 'package:flutter/material.dart';

/// Shown when SUPABASE_URL / SUPABASE_ANON_KEY were not passed at build/run time.
class MissingConfigApp extends StatelessWidget {
  const MissingConfigApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TaxTrip',
      home: Scaffold(
        appBar: AppBar(title: const Text('TaxTrip — 설정 필요')),
        body: const Padding(
          padding: EdgeInsets.all(24),
          child: SelectableText(
            'Supabase URL과 Anon Key가 비어 있습니다.\n\n'
            '실행 예 (한 줄):\n'
            'flutter run --dart-define=SUPABASE_URL=https://YOUR_REF.supabase.co '
            '--dart-define=SUPABASE_ANON_KEY=eyJhbGciOi...\n\n'
            '선택: FastAPI 연동 시 API_BASE_URL도 함께 지정\n'
            'Windows/iOS 시뮬: http://127.0.0.1:8000\n'
            'Android 에뮬: http://10.0.2.2:8000',
          ),
        ),
      ),
    );
  }
}
