-- Remove old unused exchange_rates table
-- This table is replaced by realtime_exchange_rates and tax_exchange_rates

drop table if exists public.exchange_rates;
