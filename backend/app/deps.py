from typing import Annotated, Any

import httpx
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from supabase import Client, create_client

from app.settings import Settings, get_settings

_bearer = HTTPBearer(auto_error=False)

# Global Supabase client singleton
_supabase_client: Client | None = None

def get_supabase_client() -> Client:
    global _supabase_client
    if _supabase_client is None:
        settings = get_settings()
        _supabase_client = create_client(
            settings.supabase_url,
            settings.supabase_service_role_key
        )
    return _supabase_client


def get_current_user_payload(
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> dict[str, Any]:
    if creds is None or creds.scheme.lower() != "bearer":
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED,
            detail="Missing or invalid Authorization header",
        )

    if not settings.supabase_url.strip() or "YOUR_PROJECT_REF" in settings.supabase_url:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="SUPABASE_URL is not configured on the server",
        )
    if not settings.supabase_anon_key.strip():
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="SUPABASE_ANON_KEY is not configured on the server",
        )

    url = f"{settings.supabase_url.rstrip('/')}/auth/v1/user"
    headers = {
        "Authorization": f"Bearer {creds.credentials}",
        "apikey": settings.supabase_anon_key,
    }

    try:
        res = httpx.get(url, headers=headers, timeout=10.0)
    except httpx.HTTPError:
        raise HTTPException(
            status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Failed to reach Supabase Auth API",
        )

    if res.status_code != 200:
        detail = "Invalid or expired access token"
        try:
            body = res.json()
            if isinstance(body, dict):
                detail = str(body.get("msg") or body.get("message") or body.get("error_description") or detail)
        except Exception:
            pass
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED,
            detail=detail,
        )

    data = res.json()
    if not isinstance(data, dict):
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED,
            detail="Unexpected user payload from Supabase",
        )
    return data


def get_current_user_id(
    payload: Annotated[dict[str, Any], Depends(get_current_user_payload)],
) -> str:
    sub = payload.get("id") or payload.get("sub")
    if not isinstance(sub, str) or not sub:
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED,
            detail="Token missing subject (sub)",
        )
    return sub
