from typing import Annotated

from fastapi import APIRouter, Depends

from app.deps import get_current_user_id
from app.scheduler import scheduler

router = APIRouter(prefix="/scheduler", tags=["scheduler"])


@router.get("/jobs")
def get_scheduler_jobs(
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """스케줄러 작업 상태 조회"""
    return {
        "scheduler_running": scheduler.scheduler.running,
        "jobs": scheduler.get_jobs()
    }


@router.post("/start")
def start_scheduler(
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """스케줄러 수동 시작"""
    if not scheduler.scheduler.running:
        scheduler.start()
        return {"message": "스케줄러가 시작되었습니다"}
    return {"message": "스케줄러가 이미 실행 중입니다"}


@router.post("/stop")
def stop_scheduler(
    user_id: Annotated[str, Depends(get_current_user_id)]
):
    """스케줄러 수동 중지"""
    if scheduler.scheduler.running:
        scheduler.stop()
        return {"message": "스케줄러가 중지되었습니다"}
    return {"message": "스케줄러가 이미 중지되어 있습니다"}
