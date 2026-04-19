#!/usr/bin/env python3
"""
환율 확인 스크립트 - 원화 기준으로 명확하게 표시
"""

import os
from dotenv import load_dotenv
from supabase import create_client

def get_settings():
    """환경설정 로드"""
    load_dotenv()
    class Settings:
        supabase_url = os.getenv('SUPABASE_URL')
        supabase_service_role_key = os.getenv('SUPABASE_SERVICE_ROLE_KEY')
    return Settings()

def check_exchange_rates():
    """환율 정보 확인 - 원화 기준으로 표시"""
    settings = get_settings()
    supabase = create_client(settings.supabase_url, settings.supabase_service_role_key)
    
    print("=== 실시간 환율 (원화 기준) ===")
    response = supabase.table("realtime_exchange_rates").select("*").execute()
    
    if response.data:
        for item in response.data:
            currency = item['target_currency']
            rate = item['rate']
            fetched_at = item['fetched_at']
            
            # 원화 기준으로 외화 계산
            if currency == 'KRW':
                foreign_amount = 1.0  # 1원 = 1원
                krw_amount = 1.0
                display = f"1 KRW = 1 KRW"
            elif currency == 'JPY':
                # JPY는 100엔 기준이므로 1엔당 원화로 변환
                jpy_per_krw = 100 / rate  # 1원당 엔화
                krw_per_jpy = rate / 100  # 1엔당 원화
                display = f"1 JPY = {krw_per_jpy:.4f} KRW"
            else:
                # 다른 통화: 1외화당 원화
                foreign_per_krw = 1 / rate  # 1원당 외화
                krw_per_foreign = rate  # 1외화당 원화
                display = f"1 {currency} = {krw_per_foreign:.2f} KRW"
            
            print(f"{currency}: {display} (fetched: {fetched_at})")
    else:
        print("실시간 환율 데이터 없음")
    
    print("\n=== 세금 환율 (원화 기준) ===")
    response = supabase.table("tax_exchange_rates").select("*").execute()
    
    if response.data:
        for item in response.data:
            currency = item['target_currency']
            rate = item['rate']
            effective_date = item['effective_date']
            
            # 원화 기준으로 외화 계산
            if currency == 'KRW':
                display = f"1 KRW = 1 KRW"
            elif currency == 'JPY':
                # 세금 환율은 1엔 기준
                display = f"1 JPY = {rate:.4f} KRW"
            else:
                # 다른 통화: 1외화당 원화
                display = f"1 {currency} = {rate:.2f} KRW"
            
            print(f"{currency}: {display} (effective: {effective_date})")
    else:
        print("세금 환율 데이터 없음")

if __name__ == "__main__":
    check_exchange_rates()
