from typing import Annotated, Optional

from datetime import date
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from supabase import Client, create_client

from app.deps import get_current_user_id
from app.services.exchange_rate_service import exchange_rate_service
from app.settings import get_settings

router = APIRouter(prefix="/purchases", tags=["purchases"])


class PurchaseCreate(BaseModel):
    trip_id: str
    item_name: str
    local_currency: str = Field(..., min_length=3, max_length=3)
    local_amount: float = Field(..., gt=0)
    category: str
    purchase_date: Optional[date] = None
    memo: Optional[str] = None


class PurchaseResponse(BaseModel):
    id: str
    trip_id: str
    item_name: str
    local_currency: str
    local_amount: float
    krw_amount: Optional[float]
    category: str
    purchase_date: Optional[date]
    memo: Optional[str]
    created_at: str


class TripDutyFreeRequest(BaseModel):
    trip_id: str
    entry_date: date


class TripDutyFreeResponse(BaseModel):
    trip_id: str
    total_usd_amount: float
    is_exceeded: bool
    excess_amount: float
    excess_krw: float
    duty_free_limit: float
    purchases_count: int


def get_supabase_client() -> Client:
    settings = get_settings()
    return create_client(settings.supabase_url, settings.supabase_service_role_key)


@router.post("", response_model=PurchaseResponse)
def create_purchase(
    purchase: PurchaseCreate,
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """구매 기록 생성 (환율 자동 적용)"""
    supabase = get_supabase_client()
    
    # 실시간 환율로 원화 환산
    krw_amount = exchange_rate_service.convert_to_krw(
        purchase.local_amount,
        purchase.local_currency
    )
    
    purchase_data = {
        "trip_id": purchase.trip_id,
        "item_name": purchase.item_name,
        "local_currency": purchase.local_currency.upper(),
        "local_amount": purchase.local_amount,
        "krw_amount": krw_amount,
        "category": purchase.category,
        "purchase_date": purchase.purchase_date,
        "memo": purchase.memo,
    }
    
    try:
        response = supabase.table("purchase_records").insert(purchase_data).execute()
        if not response.data:
            raise HTTPException(status_code=500, detail="구매 기록 생성 실패")
        
        return PurchaseResponse(**response.data[0])
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"DB 오류: {str(e)}")


@router.get("/trip/{trip_id}", response_model=list[PurchaseResponse])
def get_trip_purchases(
    trip_id: str,
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """여행별 구매 기록 조회"""
    supabase = get_supabase_client()
    
    try:
        response = supabase.table("purchase_records")\
            .select("*")\
            .eq("trip_id", trip_id)\
            .order("created_at", desc=True)\
            .execute()
        
        return [PurchaseResponse(**item) for item in response.data]
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"DB 오류: {str(e)}")


@router.post("/trip-duty-free-calculation", response_model=TripDutyFreeResponse)
def calculate_trip_duty_free(
    request: TripDutyFreeRequest,
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """여행별 면세 한도 초과액 계산"""
    supabase = get_supabase_client()
    
    try:
        # 여행의 모든 구매 기록 조회
        response = supabase.table("purchase_records")\
            .select("local_currency", "local_amount")\
            .eq("trip_id", request.trip_id)\
            .execute()
        
        if not response.data:
            return TripDutyFreeResponse(
                trip_id=request.trip_id,
                total_usd_amount=0.0,
                is_exceeded=False,
                excess_amount=0.0,
                excess_krw=0.0,
                duty_free_limit=800.0,
                purchases_count=0
            )
        
        # 모든 금액을 USD로 변환하여 합산
        total_usd = 0.0
        for purchase in response.data:
            if purchase["local_currency"] == "USD":
                total_usd += float(purchase["local_amount"])
            else:
                # 해당 날짜의 과세환율로 USD 변환
                usd_rate = exchange_rate_service.get_tax_rate(
                    purchase["local_currency"], 
                    request.entry_date
                )
                if usd_rate:
                    # KRW로 변환 후 USD로 다시 변환
                    krw_amount = float(purchase["local_amount"]) * usd_rate
                    usd_to_krw_rate = exchange_rate_service.get_tax_rate("USD", request.entry_date)
                    if usd_to_krw_rate:
                        total_usd += krw_amount / usd_to_krw_rate
        
        # 면세 한도 초과액 계산
        duty_result = exchange_rate_service.calculate_duty_free_excess(
            total_usd, request.entry_date
        )
        
        return TripDutyFreeResponse(
            trip_id=request.trip_id,
            total_usd_amount=total_usd,
            purchases_count=len(response.data),
            **duty_result
        )
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"계산 오류: {str(e)}")


@router.put("/{purchase_id}", response_model=PurchaseResponse)
def update_purchase(
    purchase_id: str,
    purchase: PurchaseCreate,
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """구매 기록 수정 (환율 재적용)"""
    supabase = get_supabase_client()
    
    # 실시간 환율로 원화 환산
    krw_amount = exchange_rate_service.convert_to_krw(
        purchase.local_amount,
        purchase.local_currency
    )
    
    purchase_data = {
        "item_name": purchase.item_name,
        "local_currency": purchase.local_currency.upper(),
        "local_amount": purchase.local_amount,
        "krw_amount": krw_amount,
        "category": purchase.category,
        "purchase_date": purchase.purchase_date,
        "memo": purchase.memo,
    }
    
    try:
        response = supabase.table("purchase_records")\
            .update(purchase_data)\
            .eq("id", purchase_id)\
            .execute()
        
        if not response.data:
            raise HTTPException(status_code=404, detail="구매 기록을 찾을 수 없습니다")
        
        return PurchaseResponse(**response.data[0])
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"DB 오류: {str(e)}")


@router.delete("/{purchase_id}")
def delete_purchase(
    purchase_id: str,
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """구매 기록 삭제"""
    supabase = get_supabase_client()
    
    try:
        response = supabase.table("purchase_records")\
            .delete()\
            .eq("id", purchase_id)\
            .execute()
        
        if not response.data:
            raise HTTPException(status_code=404, detail="구매 기록을 찾을 수 없습니다")
        
        return {"message": "구매 기록이 삭제되었습니다"}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"DB 오류: {str(e)}")
