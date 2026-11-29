alter table public.gem_topup_requests
  add column if not exists external_reference_id uuid,
  add column if not exists gateway_transaction_id text,
  add column if not exists checkout_url text,
  add column if not exists payment_method text;

create unique index if not exists gem_topup_external_reference_uidx
  on public.gem_topup_requests(external_reference_id)
  where external_reference_id is not null;

create unique index if not exists gem_topup_gateway_transaction_uidx
  on public.gem_topup_requests(provider, gateway_transaction_id)
  where gateway_transaction_id is not null;

create or replace function public.complete_gem_topup_from_provider(
  p_request_id uuid,
  p_provider text,
  p_gateway_transaction_id text,
  p_amount_minor bigint,
  p_currency text,
  p_success boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_request public.gem_topup_requests%rowtype;
begin
  if p_request_id is null or p_provider is null or p_gateway_transaction_id is null
     or length(trim(p_gateway_transaction_id)) = 0 then
    raise exception 'invalid payment confirmation';
  end if;

  select * into v_request
  from public.gem_topup_requests
  where id = p_request_id
  for update;

  if not found then raise exception 'topup request not found'; end if;
  if v_request.provider <> p_provider then raise exception 'payment provider mismatch'; end if;
  if v_request.amount_minor <> p_amount_minor
     or upper(v_request.currency) <> upper(p_currency) then
    raise exception 'payment amount or currency mismatch';
  end if;

  if v_request.status = 'paid' then
    if v_request.gateway_transaction_id = p_gateway_transaction_id then return; end if;
    raise exception 'topup already paid with another transaction';
  end if;
  if v_request.status <> 'pending' then
    raise exception 'topup request is not pending';
  end if;

  update public.gem_topup_requests
    set gateway_transaction_id = p_gateway_transaction_id,
        status = case when p_success then 'paid' else 'failed' end,
        verified_at = now()
    where id = p_request_id;

  if p_success then
    insert into public.gem_wallets(user_id,balance)
    values(v_request.user_id,0)
    on conflict(user_id) do nothing;

    update public.gem_wallets
      set balance = balance + v_request.gems_requested,
          updated_at = now()
      where user_id = v_request.user_id;

    insert into public.gem_transactions(
      user_id,amount,transaction_type,description,reference_id
    ) values (
      v_request.user_id,v_request.gems_requested,'topup',
      'شحن جواهر بعد تأكيد بوابة الدفع',v_request.id
    );
  end if;
end;
$$;

revoke all on function public.complete_gem_topup_from_provider(uuid,text,text,bigint,text,boolean) from public, anon, authenticated;
grant execute on function public.complete_gem_topup_from_provider(uuid,text,text,bigint,text,boolean) to service_role;