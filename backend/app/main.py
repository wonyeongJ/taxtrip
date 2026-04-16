from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.routers import me as me_router
from app.settings import get_settings

settings = get_settings()

app = FastAPI(title=settings.app_name, version="0.1.0")

_origins = [o.strip() for o in settings.cors_origins.split(",") if o.strip()]
_wildcard = not _origins or _origins == ["*"]
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"] if _wildcard else _origins,
    allow_credentials=not _wildcard,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(me_router.router)


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/")
def root():
    return {"service": settings.app_name, "docs": "/docs"}
