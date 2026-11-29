alter table public.profiles
  add column if not exists birth_date date,
  add column if not exists gender text,
  add column if not exists country_code text,
  add column if not exists country_name text,
  add column if not exists country_verified_at timestamptz,
  add column if not exists country_lock_until timestamptz,
  add column if not exists age_safety_mode boolean not null default false;

alter table public.profiles
  add constraint profiles_gender_check
  check (gender is null or gender in ('male','female','other','prefer_not_to_say')) not valid;

alter table public.profiles
  add constraint profiles_country_code_check
  check (country_code is null or country_code ~ '^[A-Z]{2}$') not valid;
