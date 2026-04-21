# TaxTrip - 여행 경비 및 환율 관리 시스템

여행 경비 추적, 환전 관리, 실시간 환율 정보를 제공하는 통합 플랫폼입니다.

## 🏗️ 시스템 구조

### Frontend (Flutter)
- **플랫폼**: Flutter
- **주요 기능**: 
  - 여행 경비 입력 및 관리
  - 환전 내역 관리
  - 실시간 환율 확인
  - 여행 요약 및 통계

### Backend (Python FastAPI)
- **프레임워크**: FastAPI
- **데이터베이스**: Supabase PostgreSQL
- **주요 기능**:
  - 환율 API 연동
  - 데이터 저장 및 관리
  - RESTful API 제공

### Database (Supabase)
- **테이블**:
  - `realtime_exchange_rates`: 실시간 환율
  - `tax_exchange_rates`: 세금 환율
  - 여행, 경비, 환전 관련 테이블

## 🚀 설치 및 실행

### 사전 요구사항
- Python 3.8+
- Flutter 3.0+
- Node.js 16+
- Git

### Backend 설치
```bash
cd backend
pip install -r requirements.txt
```

### Frontend 설치
```bash
cd frontend
flutter pub get
```

### 환경 설정
```bash
# backend/.env 파일 복사 및 설정
cp backend/.env.example backend/.env
```

필수 환경 변수:
- `SUPABASE_URL`: Supabase 프로젝트 URL
- `SUPABASE_SERVICE_ROLE_KEY`: Supabase 서비스 키
- `KOREA_EXIMBANK_API_URL`: 한국수출입은행 API URL
- `KOREA_EXIMBANK_API_KEY`: 한국수출입은행 API 키
- `CUSTOMS_API_URL`: 관세청 API URL
- `CUSTOMS_API_KEY`: 관세청 API 키

### 실행 방법
```bash
# Backend 실행
cd backend
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# Frontend 실행
cd frontend
flutter run
```

## 🔧 API 연동

### 한국수출입은행 API (실시간 환율)
- **엔드포인트**: `https://oapi.koreaexim.go.kr/site/program/financial/exchangeJSON`
- **파라미터**:
  - `authkey`: API 인증키
  - `searchdate`: 조회 날짜 (YYYYMMDD)
  - `data`: AP01 (환율 종류)

### 관세청 API (세금 환율)
- **엔드포인트**: `https://apis.data.go.kr/1220000/retrieveTriffxrtInfo`
- **파라미터**:
  - `serviceKey`: API 인증키
  - `declareDate`: 신고일자

## 🐛 트러블슈팅

### 환율 데이터 불일치 문제

**문제**: Flutter 앱에 표시되는 환율과 실제 시장 환율 차이 발생

**원인**: 
1. **잘못된 API URL**: `www.koreaexim.go.kr` 사용
2. **엔드포인트 오류**: `selectExchangeRateJson` 사용
3. **파라미터 오류**: `authKey` 대신 `authkey` 사용

**해결**:
```bash
# .env 파일 수정
KOREA_EXIMBANK_API_URL=https://oapi.koreaexim.go.kr/site/program/financial/exchangeJSON

# 코드 수정
params = {
    "authkey": api_key,  # authKey -> authkey
    "searchdate": today,
    "data": "AP01"
}
```

**올바른 API 요청**:
```bash
curl "https://oapi.koreaexim.go.kr/site/program/financial/exchangeJSON?authkey=YOUR_API_KEY&searchdate=20260417&data=AP01"
```

### SSL 인증서 문제

**문제**: API 호출 시 SSL 인증서 검증 실패

**해결**:
```python
# 개발 환경에서만 사용
with httpx.Client(timeout=20.0, verify=False) as client:
    res = client.get(api_url, params=params)
```

**주의**: 운영 환경에서는 SSL 검증을 유지해야 합니다.

### Mock 데이터 사용

**문제**: API 응답이 없을 때 Mock 데이터 사용

**해결**: Mock 데이터를 실제 시장 환율에 맞춰 업데이트
```python
data = [
    {"cur_unit": "EUR", "deal_bas_r": "1,735.31"},  # 실제 시장 환율
    {"cur_unit": "USD", "deal_bas_r": "1,472.60"},
    # ...
]
```

## 📊 데이터 흐름

1. **스케줄러 실행** (매시간/매주)
2. **API 호출**: 한국수출입은행, 관세청
3. **데이터 파싱**: 환율 정보 추출
4. **DB 저장**: Supabase에 업데이트
5. **Frontend 조회**: 실시간 환율 표시

## ⏰ 스케줄러 설정

### 실시간 환율 업데이트 (매시간)
```bash
# 스케줄러 실행
cd backend
python -m app.tasks.realtime_exchange_rates

# 자동 실행 설정 (crontab)
0 * * * * cd /path/to/taxtrip/backend && python -m app.tasks.realtime_exchange_rates
```

### 세금 환율 업데이트 (매주)
```bash
# 스케줄러 실행
cd backend
python -m app.tasks.tax_exchange_rates

# 자동 실행 설정 (crontab)
0 2 * * 1 cd /path/to/taxtrip/backend && python -m app.tasks.tax_exchange_rates
```

### 스케줄러 설정 방법

#### 1. Crontab 설정 (Linux/macOS)
```bash
# crontab 편집
crontab -e

# 실시간 환율 (매시간 정각)
0 * * * * cd /path/to/taxtrip/backend && python -m app.tasks.realtime_exchange_rates

# 세금 환율 (매주 월요일 새벽 2시)
0 2 * * 1 cd /path/to/taxtrip/backend && python -m app.tasks.tax_exchange_rates
```

#### 2. Windows Task Scheduler
```powershell
# PowerShell 스크립트 작성
$action = New-ScheduledTaskAction -Execute "python" -Argument "-m app.tasks.realtime_exchange_rates" -WorkingDirectory "C:\path\to\taxtrip\backend"
$trigger = New-ScheduledTaskTrigger -Daily -At 2am
Register-ScheduledTask -Action $action -Trigger $trigger -TaskName "TaxTrip_RealtimeRates" -Description "실시간 환율 업데이트"
```

#### 3. Docker Compose (권장)
```yaml
# docker-compose.yml
version: '3.8'
services:
  scheduler:
    build: ./backend
    command: >
      sh -c "
      while true; do
        python -m app.tasks.realtime_exchange_rates
        sleep 3600
      done
      "
    environment:
      - APP_ENV=production
    env_file:
      - .env
```

### 스케줄러 모니터링
```bash
# 로그 확인
tail -f logs/scheduler.log

# 실행 상태 확인
ps aux | grep "app.tasks"

# 최신 업데이트 시간 확인
python check_exchange_rates.py
```

### 에러 핸들링
- **API 실패**: Mock 데이터 자동 전환
- **네트워크 오류**: 재시도 로직 (3회)
- **DB 연결 실패**: 로컬 캐시 사용
- **데이터 파싱 오류**: 에러 로그 기록 및 알림

### 스케줄러 최적화 (2026-04-20 업데이트)
- **API 가용성 체크**: 한국수출입은행 API는 평일 09:00-18:00에만 제공
- **불필요한 호출 방지**: 미개방 시간에는 스케줄러가 자동으로 중단
- **로그 최적화**: 미개방 시간에는 "API not available" 메시지로 상태 표시
- **자원 절약**: 불필요한 API 호출을 방지하여 시스템 효율성 향상

#### API 가용 시간
- **한국수출입은행 API**: 평일 09:00-18:00 (KST)
  - 주말/휴일: API 미개방으로 자동 중단
- **관세청 API**: 매주 일요일 오전 9시 실행
  - 주말/휴일: 일요일에도 정상 제공
  - 참고: 관세청 API는 주말/휴일에도 응답 제공

#### 스케줄러 동작 방식
```python
# API 가용 시간 체크 로직
now = datetime.now()
is_weekday = now.weekday() < 5  # 0-4 = Monday-Friday
is_business_hours = 9 <= now.hour < 18

if not is_weekday or not is_business_hours:
    print("API not available")
    return
```

## 🔍 데이터 확인

### 환율 데이터 확인
```bash
cd backend
python check_exchange_rates.py
```

### API 테스트
```bash
# 실시간 환율 API 테스트
python -m app.tasks.realtime_exchange_rates

# 세금 환율 API 테스트
python -m app.tasks.tax_exchange_rates
```

## 🛠️ 트러블슈팅

### 일반적인 문제 해결

#### 1. 스케줄러가 동작하지 않을 때
```bash
# 프로세스 확인
tasklist | findstr python

# 스케줄러 상태 확인
python -c "from app.scheduler import ExchangeRateScheduler; s = ExchangeRateScheduler(); print('Jobs:', len(s.scheduler.get_jobs()))"

# 수동 실행 테스트
python -m app.tasks.realtime_exchange_rates
```

#### 2. 환율 데이터가 업데이트되지 않을 때
```bash
# API 가용 시간 확인
python -c "
from datetime import datetime
now = datetime.now()
print(f'현재 시간: {now}')
print(f'요일: {now.weekday()} (0=월요일)')
print(f'업무 시간: {9 <= now.hour < 18}')
"

# 최신 데이터 확인
python check_exchange_rates.py
```

#### 3. NumberFormat 표시 오류
- **문제**: 925.35가 92,535로 표시됨
- **원인**: 로케일 설정 오류
- **해결**: `NumberFormat('#,##0.00', 'en_US')` 사용

#### 4. API 응답 없음
- **한국수출입은행 API**: 평일 09:00-18:00만 제공
- **관세청 API**: 매주 일요일 오전 9시에만 업데이트
- **해결**: API 개방 시간에만 실행되도록 스케줄러 최적화됨

### 로그 확인
```bash
# 스케줄러 로그
tail -f logs/scheduler.log

# API 호출 로그
grep "API" logs/app.log

# 에러 로그
grep "ERROR" logs/app.log
```

## 🎨 UI 구조

### 메인 화면
- **여행 요약**: 전체 경비 및 환율 정보
- **환율 정보**: 실시간 환율 표시
- **환전 내역**: 환전 기록 및 잔액

### 환율 비교
- **나의 평균환전**: 사용자의 평균 환전율
- **현재 환율**: 실시간 시장 환율
- **변동률**: 퍼센트로 표시

## 📝 개발 노트

### 환율 데이터 정확성
- 실시간 환율: 한국수출입은행 API 직접 연동
- 세금 환율: 관세청 API 주간 업데이트
- Mock 데이터: API 실패 시 실제 시장 환율 기반

### 성능 최적화
- API 호출 최소화 (캐싱)
- 비동기 처리
- 에러 핸들링 강화

## 🤝 기여 가이드

1. Fork repository
2. Feature branch 생성
3. 변경 사항 커밋
4. Pull Request 제출
5. Code Review 후 Merge

## 📞 지원

- **이슈**: GitHub Issues
- **문서**: 이 README 파일
- **API 문서**: 각 API 제공업체 공식 문서

---

**버전**: 1.0.0  
**최종 업데이트**: 2026-04-17
