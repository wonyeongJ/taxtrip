# TaxTrip - 여행 경비 및 관세 예상 관리 시스템

여행 경비 추적, 환전 관리, 실시간 환율 정보를 제공하며 특히 해외 쇼핑 시 **예상 관세 및 텍스프리 환급액을 지능적으로 계산**해주는 통합 플랫폼입니다.

## 🏗️ 시스템 구조

### Frontend (Flutter)
- **플랫폼**: Flutter (Android/iOS/Web)
- **주요 기능**: 
  - **프리미엄 캘린더**: 일별 지출 내역을 시각적 카드 UI로 관리
  - **지능형 관세 엔진**: 면세 한도($800) 내 가장 유리한 공제 자동 계산
  - **실시간 환율 변동 알림**: 나의 평균 환전가 대비 현재 환율 비교
  - **상태 기반 뱃지**: Tax-Free 여부, 관세 합산 대상, 국내 미반입 등 지출 성격 직관적 표시

### Backend (Python FastAPI)
- **프레임워크**: FastAPI
- **데이터베이스**: Supabase PostgreSQL
- **주요 기능**:
  - **무중단 환율 동기화**: 한국수출입은행 API 기반 실시간 데이터 수집
  - **데이터 무결성 로직**: 공휴일/영업시간 외 대응을 위한 **7일간의 과거 영업일 탐색(Lookback)** 알고리즘
  - **통화 단위 정규화**: JPY(100단위) 등 특수 통화를 1단위 DB 데이터로 표준화

### Database (Supabase)
- **테이블**:
  - `realtime_exchange_rates`: 정규화된 실시간 환율 정보
  - `tax_exchange_rates`: 관세청 기준 주간 세금 환율
  - `travel_trips`, `purchase_records`, `exchange_records`: 핵심 도메인 데이터

## 🚀 최신 주요 기능 (2026-04-22 업데이트)

### 1. 지능형 세금 계산 엔진
- **Tax-Free 자동 추산**: 환급액을 모르는 경우, 통상 환급률인 **기본 8%를 자동 차감**하여 관세 대상 금액 계산
- **관세 최적화 로직**: '유리한 공제 우선 원칙' 적용 - 세율이 높은 품목부터 면세 한도를 적용하여 사용자 세부담 최소화
- **정밀 통화 변환**: 사용자의 평균 환전가 -> 현재 환율 순으로 우선순위를 두어 실질적인 원화 지출액 산출

### 2. 프리미엄 UI/UX 개편
- **일별 상세 카드**: 단순 텍스트 나열에서 탈피, 카테고리별 이모지 아이콘과 상태 뱃지가 포함된 세련된 카드 레이아웃 도입
- **상태 태그 시스템**: 지출 항목별로 `✓ Tax-Free`, `🚨 관세 합산 대상`, `✓ 국내 미반입(면제)` 등을 컬러 코드로 직관적 분류
- **텍스트 레이아웃 최적화**: 품목명이 긴 경우에도 잘림 없이 전체 내용을 확인할 수 있는 가변형 UI 구조

### 3. 백엔드 데이터 신뢰성 강화
- **7일 재귀 탐색(Lookback)**: API 미제공 시간대(주말/밤/이른 아침)에도 서비스가 끊기지 않도록 저장된 가장 최신 영업일 데이터를 보장
- **Mock 데이터 제거**: 테스트용 데이터를 완전히 배제하고 오직 DB 저장 실제 데이터만을 기반으로 모든 대시보드 계산 수행

## 🔧 설치 및 실행

### 사전 요구사항
- Python 3.8+
- Flutter 3.0+
- Supabase Account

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

### 실행 방법
```bash
# Backend 실행
cd backend
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# Frontend 실행
cd frontend
flutter run
```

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
