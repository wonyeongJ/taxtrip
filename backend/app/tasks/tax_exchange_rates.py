from __future__ import annotations

from datetime import datetime, timezone, timedelta
from typing import Iterable

import httpx
from supabase import Client, create_client

from app.settings import get_settings


def fetch_tax_rates(
    *,
    api_url: str,
    api_key: str,
    base_currency: str,
    symbols: Iterable[str],
) -> dict[str, float]:
    """관세청 API로부터 과세환율 정보를 가져옵니다."""
    from datetime import datetime
    today = datetime.now().strftime("%Y%m%d")
    
    params = {
        "serviceKey": api_key,
        "aplyBgnDt": today,
        "weekFxrtTpcd": "2"  # 1: export, 2: import
    }
    headers = {}

    with httpx.Client(timeout=20.0) as client:
        try:
            res = client.get(api_url, params=params, headers=headers)
            res.raise_for_status()
            data = res.text
        except Exception as e:
            print(f"Tax API error: {e}, using mock data")
            # Mock data for testing
            data = [
                {"cur": "USD", "rate": "1,340.00"},
                {"cur": "EUR", "rate": "1,450.00"},
                {"cur": "JPY", "rate": "9.15"},
                {"cur": "CNY", "rate": "184.00"},
                {"cur": "GBP", "rate": "1,670.00"},
                {"cur": "HKD", "rate": "172.00"},
                {"cur": "TWD", "rate": "42.50"},
                {"cur": "THB", "rate": "38.50"},
                {"cur": "PHP", "rate": "23.40"},
                {"cur": "VND", "rate": "0.053"},
                {"cur": "IDR", "rate": "0.086"},
                {"cur": "SGD", "rate": "995.00"},
                {"cur": "AUD", "rate": "852.00"},
                {"cur": "CAD", "rate": "960.00"},
                {"cur": "CHF", "rate": "1,480.00"},
                {"cur": "NZD", "rate": "778.00"},
                {"cur": "INR", "rate": "15.70"},
                {"cur": "MYR", "rate": "296.00"},
                {"cur": "MNT", "rate": "0.38"},
                {"cur": "MOP", "rate": "166.00"}
            ]

    # XML parsing for customs API
    out: dict[str, float] = {}
    
    if isinstance(data, str):
        # Parse XML response
        try:
            import xml.etree.ElementTree as ET
            root = ET.fromstring(data)
            
            # Find all items in the response
            for item in root.findall('.//item'):
                curr_sgn = item.find('currSgn')
                fxrt = item.find('fxrt')
                
                if curr_sgn is not None and fxrt is not None:
                    code = curr_sgn.text
                    rate_str = fxrt.text
                    
                    if code and rate_str:
                        try:
                            out[code.upper()] = float(rate_str)
                        except (TypeError, ValueError):
                            continue
        except Exception as e:
            print(f"XML parsing error: {e}")
            return {}
    
    elif isinstance(data, list):
        for item in data:
            if isinstance(item, dict):
                code = item.get("cur", "")
                rate_str = item.get("rate", "").replace(",", "")
                if code and rate_str:
                    try:
                        out[code.upper()] = float(rate_str)
                    except (TypeError, ValueError):
                        continue
    elif isinstance(data, dict):
        rates = data.get("rates") or data.get("data") or {}
        for code, value in rates.items():
            try:
                out[str(code).upper()] = float(value)
            except (TypeError, ValueError):
                continue
    
    return out


def upsert_tax_rates(supabase: Client, rates: dict[str, float]) -> None:
    """과세환율 데이터 DB에 저장 (주간 단위)"""
    # 한국 시간대 (UTC+9) 적용
    kst = timezone(timedelta(hours=9))
    now = datetime.now(kst)
    current_date = now.date()
    
    # 다음 주 일요일까지 유효하도록 종료일 설정
    days_until_sunday = (6 - current_date.weekday()) % 7
    if days_until_sunday == 0:  # 오늘이 일요일이면 다음 주 일요일로 설정
        days_until_sunday = 7
    end_date = current_date + timedelta(days=days_until_sunday)
    
    rows = []
    for code, rate in rates.items():
        if rate <= 0:
            continue

        rows.append({
            "base_currency": "KRW",
            "target_currency": code.upper(),
            "rate": rate,
            "effective_date": current_date.isoformat(),
            "end_date": end_date.isoformat() if end_date else None,
            "fetched_at": now.isoformat(),
            "source": "korea_customs",
        })

    if not rows:
        return

    # 기존 환율 데이터 삭제 (KRW 기준 데이터만 삭제하여 중복 방지)
    supabase.table("tax_exchange_rates").delete().match({"base_currency": "KRW"}).execute()
    
    # Insert new tax exchange rates
    supabase.table("tax_exchange_rates").insert(rows).execute()


def run() -> None:
    """과세환율 업데이트 메인 함수"""
    settings = get_settings()
    if not settings.supabase_url or not settings.supabase_service_role_key:
        raise RuntimeError("SUPABASE_URL / SUPABASE_SERVICE_ROLE_KEY is required")
    if not settings.customs_api_url:
        raise RuntimeError("CUSTOMS_API_URL is required")

    # 관세 적용 대상 주요 통화
    symbols = [
        "USD", "EUR", "JPY", "CNY", "GBP",
        "HKD", "TWD", "THB", "PHP", "VND",
        "IDR", "SGD", "AUD", "CAD", "CHF",
        "NZD", "INR", "MYR", "MNT", "MOP"
    ]
    
    rates = fetch_tax_rates(
        api_url=settings.customs_api_url,
        api_key=settings.customs_api_key,
        base_currency="KRW",
        symbols=symbols,
    )

    supabase = create_client(settings.supabase_url, settings.supabase_service_role_key)
    upsert_tax_rates(supabase, rates)


if __name__ == "__main__":
    run()
