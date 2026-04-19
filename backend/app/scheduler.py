from __future__ import annotations

from datetime import time
from apscheduler.schedulers.background import BackgroundScheduler
from apscheduler.triggers.cron import CronTrigger
from apscheduler.triggers.interval import IntervalTrigger

from app.tasks import realtime_exchange_rates, tax_exchange_rates


class ExchangeRateScheduler:
    def __init__(self):
        self.scheduler = BackgroundScheduler()
        self._setup_jobs()

    def _setup_jobs(self):
        """환율 업데이트 작업 설정"""
        # 매시간 실시간 환율 업데이트 (한국수출입은행 API)
        self.scheduler.add_job(
            func=realtime_exchange_rates.run,
            trigger=IntervalTrigger(hours=1),
            id="realtime_exchange_rates",
            name="실시간 환율 업데이트",
            replace_existing=True,
        )

        # 매주 일요일 오전 9시 과세환율 업데이트 (관세청 API)
        self.scheduler.add_job(
            func=tax_exchange_rates.run,
            trigger=CronTrigger(day_of_week="sun", hour=9, minute=0),
            id="tax_exchange_rates",
            name="과세환율 업데이트",
            replace_existing=True,
        )

    def start(self):
        """스케줄러 시작"""
        if not self.scheduler.running:
            self.scheduler.start()
            print("환율 업데이트 스케줄러가 시작되었습니다.")

    def stop(self):
        """스케줄러 중지"""
        if self.scheduler.running:
            self.scheduler.shutdown()
            print("환율 업데이트 스케줄러가 중지되었습니다.")

    def get_jobs(self):
        """현재 등록된 작업 정보 반환"""
        return [
            {
                "id": job.id,
                "name": job.name,
                "next_run": job.next_run_time,
                "trigger": str(job.trigger),
            }
            for job in self.scheduler.get_jobs()
        ]


# 전역 스케줄러 인스턴스
scheduler = ExchangeRateScheduler()
