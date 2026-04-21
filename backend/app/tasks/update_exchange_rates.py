from __future__ import annotations

from datetime import datetime, timezone, timedelta
from typing import Iterable

import httpx
from supabase import Client, create_client

from app.settings import get_settings


CURRENCY_UNITS = {
    "JPY": 100,
    "VND": 100,
    "IDR": 100,
}


def fetch_rates(
    *,
    api_url: str,
    api_key: str,
    base_currency: str,
    symbols: Iterable[str],
) -> dict[str, float]:
    # Example-compatible request shape:
    # <api_url>?base=KRW&symbols=USD,EUR,JPY
    params = {"base": base_currency, "symbols": ",".join(sorted(set(symbols)))}
    headers = {}
    if api_key:
        headers["apikey"] = api_key

    with httpx.Client(timeout=20.0) as client:
        res = client.get(api_url, params=params, headers=headers)
        res.raise_for_status()
        data = res.json()

    # Handle different possible response structures
    rates = data.get("rates") or data.get("data") or {}
    out: dict[str, float] = {}
    for code, value in rates.items():
        try:
            out[str(code).upper()] = float(value)
        except (TypeError, ValueError):
            continue
    return out


def upsert_rates(supabase: Client, rates: dict[str, float], *, source: str) -> None:
    # 한국 시간대 (UTC+9) 적용
    kst = timezone(timedelta(hours=9))
    now = datetime.now(kst).isoformat()
    rows = []
    for code, rate in rates.items():
        if rate <= 0:
            continue

        # Normalize JPY, VND, IDR etc. to per-1-unit if they come in as 100-unit rates
        # (Common in Korean financial APIs)
        unit = CURRENCY_UNITS.get(code.upper(), 1)
        normalized_rate = rate / unit

        # Calculate end_date (next Sunday)
        current_date = datetime.now(kst).date()
        days_until_sunday = (6 - current_date.weekday()) % 7
        if days_until_sunday == 0:
            days_until_sunday = 7
        end_date = current_date + timedelta(days=days_until_sunday)
        
        rows.append({
            "base_currency": "KRW",
            "target_currency": code.upper(),
            "rate": normalized_rate,
            "fetched_at": now,
            "effective_date": now.split('T')[0],  # Add effective_date
            "end_date": end_date.isoformat(),  # Add end_date
            "source": source,
        })

    if not rows:
        return
    supabase.table("tax_exchange_rates").insert(rows).execute()


def run() -> None:
    settings = get_settings()
    if not settings.supabase_url or not settings.supabase_service_role_key:
        raise RuntimeError("SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY is required")
    if not settings.exchange_rate_api_url:
        raise RuntimeError("EXCHANGE_RATE_API_URL is required")

    # Major tourist destinations for South Koreans
    symbols = [
        "USD", "EUR", "JPY", "CNY", "GBP",
        "HKD", "TWD", "THB", "PHP", "VND",
        "IDR", "SGD", "AUD", "CAD", "CHF",
        "NZD", "INR", "MYR", "MNT", "MOP"
    ]
    rates = fetch_rates(
        api_url=settings.exchange_rate_api_url,
        api_key=settings.exchange_rate_api_key,
        base_currency="KRW",
        symbols=symbols,
    )

    supabase = create_client(settings.supabase_url, settings.supabase_service_role_key)
    upsert_rates(supabase, rates, source="scheduled-task")


if __name__ == "__main__":
    run()
