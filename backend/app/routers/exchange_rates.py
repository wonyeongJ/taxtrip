from typing import Annotated, Optional

from datetime import date
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel

from app.deps import get_current_user_id
from app.services.exchange_rate_service import exchange_rate_service

router = APIRouter(prefix="/exchange-rates", tags=["exchange-rates"])


class ExchangeRateResponse(BaseModel):
    currency: str
    rate: Optional[float]
    source: str


class CurrencyConversionRequest(BaseModel):
    amount: float
    from_currency: str
    to_currency: str = "KRW"
    use_tax_rate: bool = False
    target_date: Optional[date] = None


class CurrencyConversionResponse(BaseModel):
    original_amount: float
    original_currency: str
    converted_amount: Optional[float]
    converted_currency: str
    exchange_rate: Optional[float]
    used_tax_rate: bool


class DutyFreeCalculationRequest(BaseModel):
    total_usd_amount: float
    entry_date: date


class DutyFreeCalculationResponse(BaseModel):
    is_exceeded: bool
    excess_amount: float
    excess_krw: float
    total_usd: float
    duty_free_limit: float


@router.get("/realtime/{currency}", response_model=ExchangeRateResponse)
def get_realtime_rate(
    currency: str,
    user_id: Annotated[str, Depends(get_current_user_id)] = None
):
    """실시간 환율 조회"""
    rate = exchange_rate_service.get_realtime_rate(currency)
    
    return ExchangeRateResponse(
        currency=currency.upper(),
        rate=rate,
        source="korea_eximbank" if rate else None
    )


@router.get("/tax/{currency}", response_model=ExchangeRateResponse)
def get_tax_rate(
    currency: str,
    target_date: date,
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """과세환율 조회"""
    rate = exchange_rate_service.get_tax_rate(currency, target_date)
    
    return ExchangeRateResponse(
        currency=currency.upper(),
        rate=rate,
        source="korea_customs" if rate else None
    )


@router.post("/convert", response_model=CurrencyConversionResponse)
def convert_currency(
    request: CurrencyConversionRequest,
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """통화 변환 (외화 → 원화)"""
    if request.amount <= 0:
        raise HTTPException(status_code=400, detail="금액은 0보다 커야 합니다.")
    
    if request.to_currency != "KRW":
        raise HTTPException(status_code=400, detail="현재는 KRW로만 변환 가능합니다.")
    
    converted_amount = exchange_rate_service.convert_to_krw(
        request.amount,
        request.from_currency,
        use_tax_rate=request.use_tax_rate,
        target_date=request.target_date
    )
    
    # 환율 조회
    if request.use_tax_rate and request.target_date:
        rate = exchange_rate_service.get_tax_rate(request.from_currency, request.target_date)
    else:
        rate = exchange_rate_service.get_realtime_rate(request.from_currency)
    
    return CurrencyConversionResponse(
        original_amount=request.amount,
        original_currency=request.from_currency.upper(),
        converted_amount=converted_amount,
        converted_currency="KRW",
        exchange_rate=rate,
        used_tax_rate=request.use_tax_rate
    )


@router.post("/duty-free-calculation", response_model=DutyFreeCalculationResponse)
def calculate_duty_free(
    request: DutyFreeCalculationRequest,
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """면세 한도 초과액 계산"""
    if request.total_usd_amount <= 0:
        raise HTTPException(status_code=400, detail="금액은 0보다 커야 합니다.")
    
    result = exchange_rate_service.calculate_duty_free_excess(
        request.total_usd_amount,
        request.entry_date
    )
    
    return DutyFreeCalculationResponse(**result)
