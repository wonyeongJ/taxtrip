-- 실시간 환율 테이블 (한국수출입은행 API 데이터)
-- Purpose: 실시간 기준 환율 저장 (1시간마다 업데이트)
-- 
create table if not exists public.realtime_exchange_rates (
  -- 고유 식별자 (UUID)
  id uuid primary key default gen_random_uuid(),
  -- 기준 통화 (기본값: KRW)
  base_currency char(3) not null default 'KRW',
  -- 목표 통화
  target_currency char(3) not null,
  -- 환율 (양수, 6자리 소수점)
  rate numeric(18, 6) not null check (rate > 0),
  -- 데이터 수집 시각
  fetched_at timestamptz not null default now(),
  -- 데이터 출처 (기본값: 한국수출입은행)
  source text default 'korea_eximbank',
  created_at timestamptz not null default now()
);

create index if not exists realtime_exchange_rates_pair_fetched_idx
  on public.realtime_exchange_rates (base_currency, target_currency, fetched_at desc);

-- latest rates for fast lookup (simple index)
create index if not exists realtime_exchange_rates_latest_idx
  on public.realtime_exchange_rates (base_currency, target_currency, fetched_at desc);

alter table public.realtime_exchange_rates enable row level security;

-- 인증된 사용자는 실시간 환율을 읽을 수 있음
create policy "realtime_exchange_rates_select_authenticated"
on public.realtime_exchange_rates for select
using (auth.role() = 'authenticated');

-- 서비스 롤(서버)만 RLS을 우회하여 데이터 관리 가능
