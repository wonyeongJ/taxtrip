from __future__ import annotations

from datetime import date, datetime, timezone
from typing import Optional

from supabase import Client, create_client

from app.settings import get_settings


class ExchangeRateService:
    def __init__(self):
        self.settings = get_settings()
        self.supabase = create_client(
            self.settings.supabase_url, 
            self.settings.supabase_service_role_key
        )

    def get_realtime_rate(self, target_currency: str) -> Optional[float]:
        """실시간 환율 조회 (KRW 기준)"""
        try:
            response = self.supabase.table("realtime_exchange_rates")\
                .select("rate")\
                .eq("base_currency", "KRW")\
                .eq("target_currency", target_currency.upper())\
                .order("fetched_at", desc=True)\
                .limit(1)\
                .execute()
            
            if response.data and len(response.data) > 0:
                return float(response.data[0]["rate"])
            return None
        except Exception as e:
            print(f"실시간 환율 조회 오류: {e}")
            return None

    def get_tax_rate(self, target_currency: str, target_date: date) -> Optional[float]:
        """특정 날짜의 과세환율 조회"""
        try:
            response = self.supabase.table("tax_exchange_rates")\
                .select("rate")\
                .eq("base_currency", "KRW")\
                .eq("target_currency", target_currency.upper())\
                .lte("effective_date", target_date)\
                .or_(f"end_date.is.null,end_date.gte.{target_date}")\
                .order("effective_date", desc=True)\
                .limit(1)\
                .execute()
            
            if response.data and len(response.data) > 0:
                return float(response.data[0]["rate"])
            return None
        except Exception as e:
            print(f"과세환율 조회 오류: {e}")
            return None

    def convert_to_krw(self, amount: float, foreign_currency: str, use_tax_rate: bool = False, target_date: Optional[date] = None) -> Optional[float]:
        """외화를 원화로 환산"""
        if amount <= 0:
            return None
            
        if use_tax_rate and target_date:
            rate = self.get_tax_rate(foreign_currency, target_date)
        else:
            rate = self.get_realtime_rate(foreign_currency)
        
        if rate is None:
            return None
            
        return amount * rate

    def calculate_duty_free_excess(self, total_usd_amount: float, entry_date: date) -> dict:
        """면세 한도 초과액 계산 ($800 기준)"""
        duty_free_limit = 800.0
        
        if total_usd_amount <= duty_free_limit:
            return {
                "is_exceeded": False,
                "excess_amount": 0.0,
                "excess_krw": 0.0,
                "total_usd": total_usd_amount,
                "duty_free_limit": duty_free_limit
            }
        
        excess_usd = total_usd_amount - duty_free_limit
        excess_krw = self.convert_to_krw(excess_usd, "USD", use_tax_rate=True, target_date=entry_date)
        
        return {
            "is_exceeded": True,
            "excess_amount": excess_usd,
            "excess_krw": excess_krw or 0.0,
            "total_usd": total_usd_amount,
            "duty_free_limit": duty_free_limit
        }


# 전역 서비스 인스턴스
exchange_rate_service = ExchangeRateService()
