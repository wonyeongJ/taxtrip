from __future__ import annotations

from datetime import datetime, timezone, timedelta
from typing import Iterable

import httpx
from supabase import Client, create_client

from app.settings import get_settings


def fetch_realtime_rates(
    *,
    api_url: str,
    api_key: str,
    base_currency: str,
    target_date_str: str, # added parameter
    symbols: Iterable[str],
) -> dict[str, float]:
    """  API  """
    params = {
        "authkey": api_key,
        "searchdate": target_date_str,
        "data": "AP01"  # AP01: 
    }
    headers = {}

    with httpx.Client(timeout=20.0) as client:
        res = client.get(api_url, params=params, headers=headers)
        print(f"API URL: {api_url}")
        print(f"Params: {params}")
        print(f"Status Code: {res.status_code}")
        print(f"Response Headers: {dict(res.headers)}")
        print(f"Response Content: {res.text[:500]}...")  # First 500 chars
        
        res.raise_for_status()
        
        if not res.text.strip() or res.text.strip() == "[]":
            return {}  # No data, return empty dict to let runner lookback

        data = res.json()

    # API 
    # API 
    out: dict[str, float] = {}
    
    # 
    if isinstance(data, list):
        for item in data:
            if isinstance(item, dict):
                cur_unit = item.get("cur_unit", "")
                if cur_unit and len(cur_unit) >= 3:
                    currency = cur_unit[:3]  # USD, EUR, JPY 
                    deal_bas_r = item.get("deal_bas_r", "").replace(",", "")
                    if deal_bas_r:
                        try:
                            rate = float(deal_bas_r)
                            # 100단위 통화(엔화 등)를 1단위로 정규화 (100엔=900원 -> 1엔=9원)
                            if "(100)" in cur_unit:
                                rate = rate / 100.0
                            elif currency in ["JPY", "VND", "IDR"] and rate > 100.0:
                                rate = rate / 100.0
                            out[currency] = rate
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


def upsert_realtime_rates(supabase: Client, rates: dict[str, float]) -> None:
    """실시간 환율 데이터 DB에 저장 (기존 데이터 업데이트)"""
    # 한국 시간대 (UTC+9) 적용
    kst = timezone(timedelta(hours=9))
    now = datetime.now(kst).isoformat()
    rows = []
    for code, rate in rates.items():
        if rate <= 0:
            continue

        rows.append({
            "base_currency": "KRW",
            "target_currency": code.upper(),
            "rate": rate,
            "fetched_at": now,
            "source": "korea_eximbank",
        })

    if not rows:
        return

    # 기존 데이터 삭제 후 새 데이터 삽입 (DELETE + INSERT 방식)
    for row in rows:
        supabase.table("realtime_exchange_rates").delete().eq(
            "base_currency", row["base_currency"]
        ).eq("target_currency", row["target_currency"]).execute()
    
    supabase.table("realtime_exchange_rates").insert(rows).execute()


def run() -> None:
    """실시간 환율 업데이트 메인 함수"""
    settings = get_settings()
    client = create_client(settings.supabase_url, settings.supabase_service_role_key)

    kst = timezone(timedelta(hours=9))
    target_date = datetime.now(kst)
    data = {}

    try:
        # 최대 7일 전까지 조회 (공휴일/주말 및 오전 운영시간 전 오픈API 미지원 고려)
        for _ in range(7):
            date_str = target_date.strftime("%Y%m%d")
            print(f"Fetching rates for {date_str}...")
            
            data = fetch_realtime_rates(
                api_url=settings.korea_eximbank_api_url,
                api_key=settings.korea_eximbank_api_key,
                base_currency="KRW",
                target_date_str=date_str,
                symbols=[]
            )
            
            if data:
                print(f"[{date_str}] 데이터 조회 성공!")
                break
                
            print(f"[{date_str}] 데이터 없음. 전일로 넘어갑니다...")
            target_date -= timedelta(days=1)
            import time
            time.sleep(0.5)
        
        if data:
            # Store in database
            upsert_realtime_rates(client, data)
            print(f"Successfully updated {len(data)} exchange rates")
        else:
            print("최대 7일을 탐색했으나 환율 데이터를 받지 못했습니다.")
            
    except Exception as e:
        print(f"Error updating exchange rates: {e}")


if __name__ == "__main__":
    run()
