-- 과세환율 테이블 (관세청 API 데이터)
-- Purpose: 주간 과세환율 저장 (매주 일요일 업데이트)
-- 
create table if not exists public.tax_exchange_rates (
  -- 고유 식별자 (UUID)
  id uuid primary key default gen_random_uuid(),
  -- 기준 통화 (기본값: KRW)
  base_currency char(3) not null default 'KRW',
  -- 대상 통화
  target_currency char(3) not null,
  -- 환율 (양수, 소수점 6자리)
  rate numeric(18, 6) not null check (rate > 0),
  -- 적용 시작일
  effective_date date not null, 
  -- 적용 종료일 (NULL이면 현재 적용 중)
  end_date date, 
  -- 데이터 수집 일시
  fetched_at timestamptz not null default now(),
  -- 데이터 출처 (기본값: korea_customs)
  source text default 'korea_customs',
  -- 생성 일시
  created_at timestamptz not null default now(),
  -- 종료일이 시작일보다 이전일 수 없음
  constraint tax_exchange_rates_date_order check (end_date is null or end_date >= effective_date)
);

create index if not exists tax_exchange_rates_pair_date_idx
  on public.tax_exchange_rates (base_currency, target_currency, effective_date desc);

-- 특정 날짜에 적용되는 과세환율을 빠르게 조회하기 위한 인덱스
create index if not exists tax_exchange_rates_effective_date_idx
  on public.tax_exchange_rates (effective_date, end_date);

alter table public.tax_exchange_rates enable row level security;

-- 인증된 사용자는 과세환율을 읽을 수 있음
create policy "tax_exchange_rates_select_authenticated"
on public.tax_exchange_rates for select
using (auth.role() = 'authenticated');

-- 서비스 롤(서버)만 RLS을 우회하여 데이터 관리 가능
