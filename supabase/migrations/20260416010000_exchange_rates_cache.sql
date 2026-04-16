-- Exchange rate cache table (KRW base)
-- Purpose: reduce external API usage by caching rates and refreshing periodically.

create table if not exists public.exchange_rates (
  id uuid primary key default gen_random_uuid(),
  base_currency char(3) not null default 'KRW',
  target_currency char(3) not null,
  rate numeric(18, 6) not null check (rate > 0),
  fetched_at timestamptz not null default now(),
  source text,
  created_at timestamptz not null default now()
);

create index if not exists exchange_rates_pair_fetched_idx
  on public.exchange_rates (base_currency, target_currency, fetched_at desc);

alter table public.exchange_rates enable row level security;

-- Authenticated users can read cached rates.
create policy "exchange_rates_select_authenticated"
on public.exchange_rates for select
using (auth.role() = 'authenticated');

-- No insert/update/delete policy for authenticated users.
-- Service role (server) can bypass RLS and manage this table.
