-- Note It! backend, part 3: store subscriptions and promo codes.
--
-- The app never says what a person is entitled to. Purchases are looked up at
-- the store by an Edge Function, which reports them here with the service
-- role; promo codes are checked by redeem_code().

create table private.store_purchases (
  token text primary key check (char_length(token) between 1 and 4000),
  source text not null check (source in ('google_play', 'app_store')),
  user_id uuid not null references auth.users (id) on delete cascade,
  entitlement_id uuid not null unique references public.entitlements (id) on delete cascade,
  product_id text not null,
  offer_id text,
  order_id text,
  checked_at timestamptz not null default now()
);
create index store_purchases_user_idx on private.store_purchases (user_id);
alter table private.store_purchases enable row level security;

-- What the store says about a purchase right now. A purchase belongs to the
-- first account that shows it; nobody else can use it.
create function public.srv_apply_purchase(
  p_source text, p_token text, p_user uuid, p_product text, p_status text, p_auto_renews boolean,
  p_starts_at timestamptz, p_expires_at timestamptz, p_linked_token text default null,
  p_offer_id text default null, p_order_id text default null, p_is_test boolean default false)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  had private.store_purchases;
  owner uuid;
  the_plan text;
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
  select p.id into the_plan from public.plans p
   where p_product = case p_source when 'google_play' then p.play_product_id else p.app_store_product_id end;
  if the_plan is null then
    return jsonb_build_object('error', 'unknown_product');
  end if;

  if had.token is null then
    insert into public.entitlements (user_id, plan, source, status, auto_renews, is_test, starts_at, expires_at)
    values (owner, the_plan, p_source, p_status, p_auto_renews, p_is_test, p_starts_at, p_expires_at)
    returning id into eid;
    insert into private.store_purchases (token, source, user_id, entitlement_id, product_id, offer_id, order_id)
    values (p_token, p_source, owner, eid, p_product, p_offer_id, p_order_id);
  else
    -- A purchase that was taken over by another one stays that way.
    update public.entitlements e
       set plan = the_plan, auto_renews = p_auto_renews, starts_at = p_starts_at, expires_at = p_expires_at,
           status = case when e.status = 'replaced' then e.status else p_status end, updated_at = now()
     where e.id = had.entitlement_id;
    update private.store_purchases s
       set product_id = p_product, offer_id = p_offer_id, order_id = coalesce(p_order_id, s.order_id), checked_at = now()
     where s.token = p_token;
  end if;

  -- Upgrade, downgrade or a new start: the purchase it came from is over.
  if p_linked_token is not null and p_status in ('active', 'grace', 'canceled') then
    update public.entitlements e
       set status = 'replaced', auto_renews = false, updated_at = now()
      from private.store_purchases s
     where s.token = p_linked_token and s.user_id = owner and e.id = s.entitlement_id;
  end if;
  return jsonb_build_object('ok', true, 'plan', the_plan, 'status', p_status);
end;
$$;

-- Refunded or charged back.
create function public.srv_void_purchase(p_token text)
returns void
language sql security definer
set search_path = ''
as $$
  update public.entitlements e
     set status = 'revoked', auto_renews = false, expires_at = least(e.expires_at, now()), updated_at = now()
    from private.store_purchases s
   where s.token = p_token and e.id = s.entitlement_id;
$$;

-- Purchases whose state may have changed without the store's message getting
-- through: about to end or ended, or on hold.
create function public.srv_purchases_to_check(p_limit integer default 50)
returns table (source text, token text, product_id text)
language sql security definer
set search_path = ''
as $$
  select s.source, s.token, s.product_id
    from private.store_purchases s join public.entitlements e on e.id = s.entitlement_id
   where s.checked_at < now() - interval '3 hours'
     and e.expires_at > now() - interval '60 days'
     and ((e.auto_renews and e.expires_at < now() + interval '1 hour') or e.status in ('grace', 'on_hold', 'paused', 'pending'))
     and e.status not in ('replaced', 'revoked', 'expired')
   order by s.checked_at
   limit least(p_limit, 200);
$$;

create function public.srv_tokens_of(p_user uuid)
returns table (source text, token text, product_id text)
language sql security definer
set search_path = ''
as $$
  select s.source, s.token, s.product_id
    from private.store_purchases s join public.entitlements e on e.id = s.entitlement_id
   where s.user_id = p_user and e.status not in ('replaced', 'revoked') and e.expires_at > now() - interval '60 days'
   order by e.expires_at desc
   limit 5;
$$;

-- ------------------------------------------------------------- promo codes
--
-- free:             gives the plan for a number of days. No purchase exists
--                   and none is pretended; it ends by itself.
-- percent / fixed:  a discount can only be given by the store. The code
--                   unlocks an offer set up in the Play Console (tag in
--                   play_offer_tag) that the app then buys normally.

create table private.promo_codes (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code ~ '^[A-Z0-9]{4,32}$'),
  kind text not null check (kind in ('free', 'percent', 'fixed')),
  plan text not null references public.plans (id) check (plan <> 'basic'),
  days integer check (days between 1 and 3660),
  percent smallint check (percent between 1 and 99),
  amount_cents integer check (amount_cents > 0),
  currency text check (currency ~ '^[A-Z]{3}$'),
  play_offer_tag text check (char_length(play_offer_tag) between 1 and 20),
  starts_at timestamptz not null default now(),
  expires_at timestamptz,
  max_uses integer check (max_uses > 0),
  uses integer not null default 0,
  -- Null = anyone. Otherwise only these addresses, in lower case.
  only_emails text[],
  new_accounts_only boolean not null default false,
  disabled boolean not null default false,
  note text not null default '',
  created_at timestamptz not null default now(),
  constraint promo_shape check (case kind
    when 'free' then days is not null
    when 'percent' then percent is not null and play_offer_tag is not null
    else amount_cents is not null and currency is not null and play_offer_tag is not null end)
);
alter table private.promo_codes enable row level security;

create table private.promo_redemptions (
  code_id uuid not null references private.promo_codes (id),
  user_id uuid not null references auth.users (id) on delete cascade,
  entitlement_id uuid references public.entitlements (id) on delete set null,
  redeemed_at timestamptz not null default now(),
  primary key (code_id, user_id)
);
create index promo_redemptions_user_idx on private.promo_redemptions (user_id);
alter table private.promo_redemptions enable row level security;

-- Wrong codes, to stop guessing.
create table private.promo_misses (
  user_id uuid not null references auth.users (id) on delete cascade,
  at timestamptz not null default now()
);
create index promo_misses_idx on private.promo_misses (user_id, at);
alter table private.promo_misses enable row level security;

create function private.redeem_code(p_code text)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  typed text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  c private.promo_codes;
  person auth.users;
  since timestamptz;
  eid uuid;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  -- One at a time per person, so the count below can't be outrun.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('promo:' || uid::text, 0));
  delete from private.promo_misses m where m.user_id = uid and m.at < now() - interval '1 hour';
  if (select count(*) from private.promo_misses m where m.user_id = uid) >= 10 then
    return jsonb_build_object('error', 'too_many');
  end if;

  select * into c from private.promo_codes p where p.code = typed for update;
  if not found or c.disabled or c.starts_at > now() then
    insert into private.promo_misses (user_id) values (uid);
    return jsonb_build_object('error', 'invalid');
  end if;
  select * into person from auth.users u where u.id = uid;
  if person.email_confirmed_at is null
     or (c.only_emails is not null and not lower(person.email) = any (c.only_emails))
     or (c.new_accounts_only and person.created_at < now() - interval '14 days') then
    insert into private.promo_misses (user_id) values (uid);
    return jsonb_build_object('error', 'not_for_you');
  end if;
  if exists (select 1 from private.promo_redemptions r where r.code_id = c.id and r.user_id = uid) then
    if c.kind = 'free' then
      return jsonb_build_object('error', 'used');
    end if;
    -- A discount may be asked for again until it is bought.
  else
    if c.expires_at is not null and c.expires_at <= now() then
      return jsonb_build_object('error', 'expired');
    end if;
    if c.max_uses is not null and c.uses >= c.max_uses then
      return jsonb_build_object('error', 'used_up');
    end if;
    update private.promo_codes p set uses = p.uses + 1 where p.id = c.id;
    insert into private.promo_redemptions (code_id, user_id) values (c.id, uid);
  end if;

  if c.kind <> 'free' then
    if c.expires_at is not null and c.expires_at <= now() then
      return jsonb_build_object('error', 'expired');
    end if;
    return jsonb_build_object('ok', true, 'kind', c.kind, 'plan', c.plan, 'offer_tag', c.play_offer_tag,
                              'percent', c.percent, 'amount_cents', c.amount_cents, 'currency', c.currency);
  end if;

  -- Another gift of the same plan starts when the current one ends.
  select coalesce(max(e.expires_at), now()) into since
    from public.entitlements e
   where e.user_id = uid and e.source = 'promo' and e.plan = c.plan and e.status = 'active' and e.expires_at > now();
  insert into public.entitlements (user_id, plan, source, status, starts_at, expires_at)
  values (uid, c.plan, 'promo', 'active', since, since + make_interval(days => c.days))
  returning id into eid;
  update private.promo_redemptions r set entitlement_id = eid where r.code_id = c.id and r.user_id = uid;
  return jsonb_build_object('ok', true, 'kind', 'free', 'plan', c.plan, 'days', c.days,
                            'until', since + make_interval(days => c.days));
end;
$$;
revoke all on function private.redeem_code(text) from public;
grant execute on function private.redeem_code(text) to authenticated;

create function public.redeem_code(p_code text)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.redeem_code(p_code) $$;
revoke all on function public.redeem_code(text) from public, anon;
grant execute on function public.redeem_code(text) to authenticated;

-- For the owner, in the dashboard's SQL editor. Examples:
--   select * from private.create_codes(p_plan => 'smart', p_days => 30);
--   select * from private.create_codes(5, 'genius', p_days => 365, p_expires_at => '2027-03-01');
--   select * from private.create_codes(p_plan => 'smart', p_kind => 'percent', p_percent => 50,
--                                      p_offer_tag => 'half-price', p_max_uses => 100, p_code => 'LAUNCH50');
create function private.create_codes(
  p_count integer default 1, p_plan text default 'smart', p_kind text default 'free', p_days integer default null,
  p_percent integer default null, p_amount_cents integer default null, p_currency text default null,
  p_offer_tag text default null, p_max_uses integer default 1, p_expires_at timestamptz default null,
  p_emails text[] default null, p_new_accounts_only boolean default false, p_code text default null, p_note text default '')
returns setof text
language plpgsql
set search_path = ''
as $$
declare
  letters constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; -- none that look alike
  raw bytea;
  made text;
begin
  if p_count not between 1 and 1000 or (p_code is not null and p_count <> 1) then
    raise exception 'between 1 and 1000 codes, and only one with a chosen name';
  end if;
  for i in 1 .. p_count loop
    if p_code is null then
      raw := extensions.gen_random_bytes(12);
      select string_agg(substr(letters, 1 + get_byte(raw, n) % length(letters), 1), '') into made
        from generate_series(0, 11) n;
    else
      made := upper(regexp_replace(p_code, '[^A-Za-z0-9]', '', 'g'));
    end if;
    insert into private.promo_codes (code, kind, plan, days, percent, amount_cents, currency, play_offer_tag,
                                     max_uses, expires_at, only_emails, new_accounts_only, note)
    values (made, p_kind, p_plan, p_days, p_percent, p_amount_cents, upper(p_currency), p_offer_tag, p_max_uses,
            p_expires_at, (select array_agg(lower(trim(e))) from unnest(p_emails) e), p_new_accounts_only, p_note);
    return next case when p_code is null then regexp_replace(made, '(.{4})(?=.)', '\1-', 'g') else made end;
  end loop;
end;
$$;
revoke all on function private.create_codes(integer, text, text, integer, integer, integer, text, text, integer,
  timestamptz, text[], boolean, text, text) from public;
