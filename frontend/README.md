# taxtrip_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Local Run With Supabase `dart-define`

1. Copy `.env.local.example` to `.env.local`.
2. Fill `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
3. Run:

```powershell
cd d:\taxtrip\frontend
.\scripts\flutter_run.ps1
```

Optional:
- Set `API_BASE_URL` in `.env.local` for FastAPI integration.
- VS Code launch template: `frontend/.vscode/launch.json`.
