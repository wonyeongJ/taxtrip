-- TaxTrip: initial schema for Supabase (PostgreSQL)
-- Auth users live in auth.users; app profile data extends them in public.profiles.

-- ---------------------------------------------------------------------------
-- Extensions
-- ---------------------------------------------------------------------------
create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Profiles (1:1 with auth.users)
-- ---------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute procedure public.set_updated_at();

-- Auto-create profile row when a new auth user is registered
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', new.email)
  );
  return new;
end;
$$;

create trigger on_auth_user_created
after insert on auth.users
for each row execute procedure public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Travel trips
-- ---------------------------------------------------------------------------
create table public.travel_trips (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  start_date date not null,
  end_date date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint travel_trips_date_order check (end_date >= start_date)
);

create index travel_trips_user_id_idx on public.travel_trips (user_id);
create index travel_trips_dates_idx on public.travel_trips (user_id, start_date, end_date);

create trigger travel_trips_set_updated_at
before update on public.travel_trips
for each row execute procedure public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Exchange records (환전)
-- exchange_rate: KRW per 1 unit of foreign_currency (예: USD면 1 USD = rate KRW)
-- krw_amount: 해당 거래에서 사용·환전한 원화 총액
-- ---------------------------------------------------------------------------
create table public.exchange_records (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  trip_id uuid references public.travel_trips (id) on delete set null,
  record_date date not null,
  foreign_currency char(3) not null,
  exchange_rate numeric(18, 6) not null check (exchange_rate > 0),
  krw_amount numeric(18, 2) not null check (krw_amount >= 0),
  note text,
  created_at timestamptz not null default now()
);

create index exchange_records_user_id_idx on public.exchange_records (user_id);
create index exchange_records_trip_id_idx on public.exchange_records (trip_id);
create index exchange_records_record_date_idx on public.exchange_records (user_id, record_date desc);

-- ---------------------------------------------------------------------------
-- Purchase records (지출, 여행 단위)
-- local_amount: 현지 통화 금액
-- ---------------------------------------------------------------------------
create table public.purchase_records (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references public.travel_trips (id) on delete cascade,
  item_name text not null,
  local_currency char(3) not null,
  local_amount numeric(18, 2) not null check (local_amount >= 0),
  category text not null,
  purchase_date date,
  memo text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index purchase_records_trip_id_idx on public.purchase_records (trip_id);
create index purchase_records_category_idx on public.purchase_records (trip_id, category);

create trigger purchase_records_set_updated_at
before update on public.purchase_records
for each row execute procedure public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.travel_trips enable row level security;
alter table public.exchange_records enable row level security;
alter table public.purchase_records enable row level security;

-- profiles: users can read/update only their row
create policy "profiles_select_own"
on public.profiles for select
using (auth.uid() = id);

create policy "profiles_update_own"
on public.profiles for update
using (auth.uid() = id);

-- travel_trips
create policy "travel_trips_select_own"
on public.travel_trips for select
using (auth.uid() = user_id);

create policy "travel_trips_insert_own"
on public.travel_trips for insert
with check (auth.uid() = user_id);

create policy "travel_trips_update_own"
on public.travel_trips for update
using (auth.uid() = user_id);

create policy "travel_trips_delete_own"
on public.travel_trips for delete
using (auth.uid() = user_id);

-- exchange_records
create policy "exchange_records_select_own"
on public.exchange_records for select
using (auth.uid() = user_id);

create policy "exchange_records_insert_own"
on public.exchange_records for insert
with check (auth.uid() = user_id);

create policy "exchange_records_update_own"
on public.exchange_records for update
using (auth.uid() = user_id);

create policy "exchange_records_delete_own"
on public.exchange_records for delete
using (auth.uid() = user_id);

-- purchase_records: ownership via parent trip
create policy "purchase_records_select_own"
on public.purchase_records for select
using (
  exists (
    select 1 from public.travel_trips t
    where t.id = purchase_records.trip_id and t.user_id = auth.uid()
  )
);

create policy "purchase_records_insert_own"
on public.purchase_records for insert
with check (
  exists (
    select 1 from public.travel_trips t
    where t.id = trip_id and t.user_id = auth.uid()
  )
);

create policy "purchase_records_update_own"
on public.purchase_records for update
using (
  exists (
    select 1 from public.travel_trips t
    where t.id = purchase_records.trip_id and t.user_id = auth.uid()
  )
);

create policy "purchase_records_delete_own"
on public.purchase_records for delete
using (
  exists (
    select 1 from public.travel_trips t
    where t.id = purchase_records.trip_id and t.user_id = auth.uid()
  )
);
