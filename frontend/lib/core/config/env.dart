/// Values from `--dart-define=KEY=value` (recommended for release builds).
///
/// Local run example (PowerShell):
/// flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co `
///   --dart-define=SUPABASE_ANON_KEY=eyJ... `
///   --dart-define=API_BASE_URL=http://127.0.0.1:8000
class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// FastAPI base URL (no trailing slash). Android emulator: http://10.0.2.2:8000
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );
}
