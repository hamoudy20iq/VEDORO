alter table public.profiles
  add constraint profiles_birth_date_not_future
  check (birth_date is null or birth_date <= current_date) not valid;

create or replace function public.set_profile_age_safety_mode()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.age_safety_mode := coalesce(
    new.birth_date > (current_date - interval '18 years')::date,
    false
  );
  return new;
end;
$$;

drop trigger if exists trg_set_profile_age_safety_mode on public.profiles;
create trigger trg_set_profile_age_safety_mode
before insert or update of birth_date on public.profiles
for each row execute function public.set_profile_age_safety_mode();
