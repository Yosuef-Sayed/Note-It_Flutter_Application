-- Nauta backend, part 7: yearly plans, and promo codes that belong to Google
-- Play alone.

-- ------------------------------------------------------- what is on sale
--
-- Which plan each thing a store sells stands for. On Google Play a plan is
-- one subscription with a base plan per billing period; the App Store has a
-- product per period. How much room a plan has is said once, in public.plans:
-- paying by the year changes nothing about it.

create table private.store_products (
  source text not null check (source in ('google_play', 'app_store')),
  product_id text not null,
  base_plan text not null default '',
  plan text not null references public.plans (id) check (plan <> 'basic'),
  period text not null check (period in ('month', 'year')),
  primary key (source, product_id, base_plan)
);
alter table private.store_products enable row level security;

insert into private.store_products (source, product_id, base_plan, plan, period) values
  ('google_play', 'nauta_smart', 'monthly', 'smart', 'month'),
  ('google_play', 'nauta_smart', 'yearly', 'smart', 'year'),
  ('google_play', 'nauta_genius', 'monthly', 'genius', 'month'),
  ('google_play', 'nauta_genius', 'yearly', 'genius', 'year'),
  ('app_store', 'nauta_smart', '', 'smart', 'month'),
  ('app_store', 'nauta_smart_yearly', '', 'smart', 'year'),
  ('app_store', 'nauta_genius', '', 'genius', 'month'),
  ('app_store', 'nauta_genius_yearly', '', 'genius', 'year');

-- period: how often it is paid. trial: free for now, by a code or an offer of
-- the store. next_plan, next_period: what it turns into when this time is
-- over, after somebody chose a smaller plan.
alter table public.entitlements
  add column period text check (period in ('month', 'year')),
  add column trial boolean not null default false,
  add column next_plan text references public.plans (id);

-- promo_code: the code Google says was used, for the owner to look at.
alter table private.store_purchases
  add column base_plan text,
  add column promo_code text;

drop function public.srv_apply_purchase(text, text, uuid, text, text, boolean, timestamptz, timestamptz, text, text, text, boolean);

-- What the store says about a purchase right now. A purchase belongs to the
-- first account that shows it; nobody else can use it.
create function public.srv_apply_purchase(
  p_source text, p_token text, p_user uuid, p_product text, p_status text, p_auto_renews boolean,
  p_starts_at timestamptz, p_expires_at timestamptz, p_linked_token text default null,
  p_offer_id text default null, p_order_id text default null, p_is_test boolean default false,
  p_base_plan text default null, p_trial boolean default false, p_promo_code text default null,
  p_next_product text default null)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  had private.store_purchases;
  owner uuid;
  sold private.store_products;
  after_plan text;
  eid uuid;
begin
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_token, 0));
  select * into had from private.store_purchases s where s.token = p_token;
  owner := coalesce(had.user_id, p_user);
  if owner is null then
    -- Its account isn't known yet; the app reports it after the purchase.
    return jsonb_build_object('error', 'unclaimed');
  end if;
  if p_user is not null and had.user_id is not null and had.user_id <> p_user then
    return jsonb_build_object('error', 'other_account');
  end if;
  select * into sold from private.store_products d
   where d.source = p_source and d.product_id = p_product and d.base_plan = coalesce(p_base_plan, '');
  if sold.plan is null then
    return jsonb_build_object('error', 'unknown_product');
  end if;
  select d.plan into after_plan from private.store_products d
   where d.source = p_source and d.product_id = p_next_product limit 1;

  if had.token is null then
    insert into public.entitlements (user_id, plan, period, trial, next_plan, source, status, auto_renews, is_test,
                                     starts_at, expires_at)
    values (owner, sold.plan, sold.period, p_trial, after_plan, p_source, p_status, p_auto_renews, p_is_test,
            p_starts_at, p_expires_at)
    returning id into eid;
    insert into private.store_purchases (token, source, user_id, entitlement_id, product_id, base_plan, offer_id,
                                         promo_code, order_id)
    values (p_token, p_source, owner, eid, p_product, p_base_plan, p_offer_id, p_promo_code, p_order_id);
  else
    -- A purchase that was taken over by another one stays that way.
    update public.entitlements e
       set plan = sold.plan, period = sold.period, trial = p_trial, next_plan = after_plan,
           auto_renews = p_auto_renews, starts_at = p_starts_at, expires_at = p_expires_at,
           status = case when e.status = 'replaced' then e.status else p_status end, updated_at = now()
     where e.id = had.entitlement_id;
    update private.store_purchases s
       set product_id = p_product, base_plan = p_base_plan, offer_id = p_offer_id,
           promo_code = coalesce(p_promo_code, s.promo_code), order_id = coalesce(p_order_id, s.order_id),
           checked_at = now()
     where s.token = p_token;
  end if;

  -- Upgrade, downgrade or a new start: the purchase it came from is over.
  if p_linked_token is not null and p_status in ('active', 'grace', 'canceled') then
    update public.entitlements e
       set status = 'replaced', auto_renews = false, updated_at = now()
      from private.store_purchases s
     where s.token = p_linked_token and s.user_id = owner and e.id = s.entitlement_id;
  end if;
  return jsonb_build_object('ok', true, 'plan', sold.plan, 'period', sold.period, 'status', p_status);
end;
$$;
revoke all on function public.srv_apply_purchase(text, text, uuid, text, text, boolean, timestamptz, timestamptz, text,
  text, text, boolean, text, boolean, text, text) from public, anon, authenticated;
grant execute on function public.srv_apply_purchase(text, text, uuid, text, text, boolean, timestamptz, timestamptz, text,
  text, text, boolean, text, boolean, text, text) to service_role;

-- Plan, limits and use, for the account screen.
create or replace function private.account_state()
returns jsonb
language plpgsql stable security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  plan public.plans;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  plan := private.plan_of(uid);
  return jsonb_build_object(
    'plan', plan.id,
    'text_used', coalesce((select a.text_bytes from private.accounts a where a.user_id = uid), 0),
    'text_limit', plan.text_bytes,
    'media_used', private.media_used(uid),
    'media_limit', plan.media_bytes,
    'max_file', plan.max_file_bytes,
    -- The one that decides now, or else the last one that did.
    'entitlement', (
      select jsonb_build_object('plan', e.plan, 'period', e.period, 'source', e.source, 'status', e.status,
                                'auto_renews', e.auto_renews, 'trial', e.trial, 'next_plan', e.next_plan,
                                'expires_at', e.expires_at, 'is_test', e.is_test)
        from public.entitlements e join public.plans q on q.id = e.plan
       where e.user_id = uid and e.status not in ('pending', 'replaced')
       order by (e.status in ('active', 'grace', 'canceled') and e.expires_at > now()) desc, q.rank desc, e.expires_at desc
       limit 1));
end;
$$;

-- ------------------------------------------------------------- promo codes
--
-- Codes are made in the Play Console and typed into Google's own payment
-- sheet. Google decides what they are worth and to whom; here they arrive as
-- an ordinary purchase with a free trial, checked like any other. Nothing is
-- left for a list of codes of our own to do.
--
-- Dropped only while nobody has used one: a plan that was given away, or the
-- record of it, must not disappear.

do $$
begin
  if exists (select 1 from private.promo_redemptions) or exists (select 1 from public.entitlements where source = 'promo') then
    raise exception 'promo codes have been used; keep their records before dropping them';
  end if;
end $$;

drop function public.redeem_code(text, text);
drop function private.redeem_code(text, text);
drop function private.create_codes(integer, text[], text, integer, integer, integer, text, text, integer, timestamptz,
  text[], boolean, text, text);
drop function private.address_fingerprint(text);
drop table private.promo_log;
drop table private.promo_redemptions;
drop table private.promo_codes;
delete from vault.secrets where name = 'promo_pepper';

alter table public.entitlements
  drop constraint entitlements_source_check,
  add constraint entitlements_source_check check (source in ('google_play', 'app_store'));

-- Said by private.store_products now. The price is the store's alone.
alter table public.plans
  drop column play_product_id,
  drop column app_store_product_id,
  drop column price_cents;
