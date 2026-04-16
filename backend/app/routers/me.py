from typing import Annotated, Any

from fastapi import APIRouter, Depends

from app.deps import get_current_user_id, get_current_user_payload

router = APIRouter(prefix="/me", tags=["auth"])


@router.get("", summary="Current user from Supabase access token")
def read_me(
    user_id: Annotated[str, Depends(get_current_user_id)],
    payload: Annotated[dict[str, Any], Depends(get_current_user_payload)],
) -> dict[str, Any]:
    return {
        "user_id": user_id,
        "email": payload.get("email"),
        "role": payload.get("role"),
    }
