param(
  [string]$EnvFile = ".env.local"
)

$ErrorActionPreference = "Stop"

if (!(Test-Path -LiteralPath $EnvFile)) {
  Write-Error "Env file not found: $EnvFile`nCopy .env.local.example to .env.local and fill values first."
}

$kv = @{}
Get-Content -LiteralPath $EnvFile | ForEach-Object {
  $line = $_.Trim()
  if ($line.Length -eq 0 -or $line.StartsWith("#")) {
    return
  }
  $parts = $line -split "=", 2
  if ($parts.Count -ne 2) {
    return
  }
  $kv[$parts[0].Trim()] = $parts[1].Trim()
}

$required = @("SUPABASE_URL", "SUPABASE_ANON_KEY")
foreach ($key in $required) {
  if (-not $kv.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($kv[$key])) {
    Write-Error "Missing required key in ${EnvFile}: ${key}"
  }
}

$args = @(
  "run",
  "--dart-define=SUPABASE_URL=$($kv["SUPABASE_URL"])",
  "--dart-define=SUPABASE_ANON_KEY=$($kv["SUPABASE_ANON_KEY"])"
)

if ($kv.ContainsKey("API_BASE_URL") -and -not [string]::IsNullOrWhiteSpace($kv["API_BASE_URL"])) {
  $args += "--dart-define=API_BASE_URL=$($kv["API_BASE_URL"])"
}

flutter @args
