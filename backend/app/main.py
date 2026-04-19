from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.routers import me as me_router
from app.routers import exchange_rates as exchange_rates_router
from app.routers import purchases as purchases_router
from app.routers import scheduler as scheduler_router
from app.settings import get_settings
from app.scheduler import scheduler

settings = get_settings()

app = FastAPI(title=settings.app_name, version="0.1.0")

# 앱 시작 시 스케줄러 시작
@app.on_event("startup")
def startup_event():
    scheduler.start()

# 앱 종료 시 스케줄러 중지
@app.on_event("shutdown")
def shutdown_event():
    scheduler.stop()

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
app.include_router(exchange_rates_router.router)
app.include_router(purchases_router.router)
app.include_router(scheduler_router.router)


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/")
def root():
    return {"service": settings.app_name, "docs": "/docs"}
