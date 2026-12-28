-- Nauta backend, part 6: the app's new name, reminders on notes, new plan
-- limits, and promo codes that work out what is left to pay.

-- --------------------------------------------------------- note reminders

-- Wall-clock time wherever the person is, as in tasks.
alter table public.notes add column remind_at text check (remind_at ~ '^\d{4}-\d\d-\d\dT\d\d:\d\d$');
grant insert (remind_at), update (remind_at) on public.notes to authenticated;

-- ------------------------------------------------------------------- plans

alter table public.plans alter column text_bytes drop not null;
alter table public.plans add column price_cents integer not null default 0 check (price_cents >= 0);
comment on column public.plans.text_bytes is 'Null = no limit.';
comment on column public.plans.price_cents is
  'A month in US cents, to work out what a promo code leaves to pay. What people are charged is the store''s price in their country.';

update public.plans p
   set text_bytes = v.text_bytes, media_bytes = v.media_bytes, max_file_bytes = 52428800, price_cents = v.price_cents,
       play_product_id = v.product, app_store_product_id = v.product
  from (values
    ('basic',  26214400::bigint,   52428800::bigint,   0, null),
    ('smart',  131072000,         262144000,         400, 'nauta_smart'),
    ('genius', null,             1073741824,         600, 'nauta_genius')) v (id, text_bytes, media_bytes, price_cents, product)
 where p.id = v.id;

-- ------------------------------------------------------------- promo codes
--
-- The server works out what is left to pay for the plan someone picks:
--   nothing    the code gives the plan for its number of days. The store is
--              not involved, and no purchase is recorded.
--   something  only the store can take money. The code names an offer set up
--              there (play_offer_tag), which the app then buys normally.

alter table private.promo_codes add column plans text[];
update private.promo_codes set plans = array[plan];
alter table private.promo_codes
  alter column plans set not null,
  add constraint promo_plans check (cardinality(plans) between 1 and 2 and plans <@ array['smart', 'genius']),
  drop constraint promo_shape,
  drop constraint promo_codes_percent_check,
  add constraint promo_codes_percent_check check (percent between 1 and 100),
  drop column plan,
  add constraint promo_shape check (case kind
    when 'free' then days is not null
    when 'percent' then percent is not null and (case when percent = 100 then days else char_length(play_offer_tag) end) is not null
    else amount_cents is not null and currency is not null and play_offer_tag is not null end);

-- Kept when an account is deleted, without saying whose it was: the
-- fingerprint only shows that an address has used the code, so deleting the
-- account and signing up again doesn't make the code new.
drop table private.promo_redemptions;
create table private.promo_redemptions (
  id bigint generated always as identity primary key,
  code_id uuid not null references private.promo_codes (id),
  user_id uuid references auth.users (id) on delete set null,
  fingerprint text not null,
  plan text not null references public.plans (id),
  price_cents integer not null,
  balance_cents integer not null,
  days integer,
  entitlement_id uuid references public.entitlements (id) on delete set null,
  redeemed_at timestamptz not null default now(),
  unique (code_id, user_id),
  unique (code_id, fingerprint)
);
create index promo_redemptions_user_idx on private.promo_redemptions (user_id);
create index promo_redemptions_entitlement_idx on private.promo_redemptions (entitlement_id);
alter table private.promo_redemptions enable row level security;

-- Every try, for the owner to look at and to stop guessing.
drop table private.promo_misses;
create table private.promo_log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  user_id uuid references auth.users (id) on delete set null,
  code text not null,
  plan text,
  result text not null
);
create index promo_log_user_idx on private.promo_log (user_id, at);
alter table private.promo_log enable row level security;

do $$
begin
  if not exists (select 1 from vault.secrets where name = 'promo_pepper') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'promo_pepper',
                                'Makes fingerprints of addresses that used a promo code');
  end if;
end $$;

-- The same for a.b+c@gmail.com and ab@googlemail.com: one mailbox.
create function private.address_fingerprint(p_email text)
returns text
language plpgsql stable security definer
set search_path = ''
as $$
declare
  box text := split_part(lower(trim(p_email)), '@', 1);
  host text := split_part(lower(trim(p_email)), '@', 2);
begin
  box := split_part(box, '+', 1);
  if host in ('gmail.com', 'googlemail.com') then
    box := replace(box, '.', '');
    host := 'gmail.com';
  end if;
  return encode(extensions.hmac(box || '@' || host,
    (select s.decrypted_secret from vault.decrypted_secrets s where s.name = 'promo_pepper'), 'sha256'), 'hex');
end;
$$;
revoke all on function private.address_fingerprint(text) from public;

drop function public.redeem_code(text);
drop function private.redeem_code(text);

-- Without p_plan, a code for several plans answers which ones, and nothing is
-- used up yet.
create function private.redeem_code(p_code text, p_plan text)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  typed text := left(upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g')), 40);
  c private.promo_codes;
  person auth.users;
  mark text;
  target public.plans;
  had private.promo_redemptions;
  balance integer;
  since timestamptz;
  until timestamptz;
  eid uuid;
  verdict text;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  -- One at a time per person, so the count below can't be outrun.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('promo:' || uid::text, 0));
  if (select count(*) from private.promo_log l
       where l.user_id = uid and l.at > now() - interval '1 hour' and l.result in ('invalid', 'not_for_you')) >= 10 then
    return jsonb_build_object('error', 'too_many');
  end if;

  select * into c from private.promo_codes p where p.code = typed for update;
  select * into person from auth.users u where u.id = uid;
  if c.id is null or c.disabled or c.starts_at > now() or (p_plan is not null and not p_plan = any (c.plans)) then
    verdict := 'invalid';
  elsif person.email_confirmed_at is null
     or (c.only_emails is not null and not lower(person.email) = any (c.only_emails))
     or (c.new_accounts_only and person.created_at < now() - interval '14 days') then
    verdict := 'not_for_you';
  elsif c.expires_at is not null and c.expires_at <= now() then
    verdict := 'expired';
  end if;
  if verdict is null then
    mark := private.address_fingerprint(person.email);
    select * into had from private.promo_redemptions r
     where r.code_id = c.id and (r.user_id = uid or r.fingerprint = mark) limit 1;
    -- A discount may be asked for again until it is bought.
    if had.id is not null and (had.balance_cents = 0 or had.user_id is distinct from uid) then
      verdict := 'used';
    elsif had.id is null and c.max_uses is not null and c.uses >= c.max_uses then
      verdict := 'used_up';
    end if;
  end if;
  if verdict is not null then
    insert into private.promo_log (user_id, code, plan, result) values (uid, typed, p_plan, verdict);
    return jsonb_build_object('error', verdict);
  end if;

  if p_plan is null and cardinality(c.plans) > 1 then
    return jsonb_build_object('ok', true, 'kind', 'choose', 'days', c.days,
      'plans', (select jsonb_agg(p.id order by p.rank) from public.plans p where p.id = any (c.plans)));
  end if;
  select * into target from public.plans p where p.id = coalesce(p_plan, c.plans[1]);

  balance := case c.kind
    when 'free' then 0
    when 'percent' then target.price_cents - round(target.price_cents * c.percent / 100.0)::integer
    else greatest(target.price_cents - c.amount_cents, 0) end;

  -- Free days on top of the same or a bigger plan someone is paying for would
  -- be lost: the store goes on charging.
  if balance = 0 and exists (
       select 1 from public.entitlements e join public.plans q on q.id = e.plan
        where e.user_id = uid and e.source <> 'promo' and e.status in ('active', 'grace', 'canceled')
          and e.expires_at > now() and q.rank >= target.rank) then
    insert into private.promo_log (user_id, code, plan, result) values (uid, typed, target.id, 'has_plan');
    return jsonb_build_object('error', 'has_plan');
  end if;

  if had.id is null then
    update private.promo_codes p set uses = p.uses + 1 where p.id = c.id;
    insert into private.promo_redemptions (code_id, user_id, fingerprint, plan, price_cents, balance_cents, days)
    values (c.id, uid, mark, target.id, target.price_cents, balance, case when balance = 0 then coalesce(c.days, 30) end)
    returning * into had;
  end if;
  insert into private.promo_log (user_id, code, plan, result)
  values (uid, typed, target.id, case when balance = 0 then 'given' else 'offer' end);

  if balance > 0 then
    return jsonb_build_object('ok', true, 'kind', c.kind, 'plan', target.id, 'offer_tag', c.play_offer_tag,
                              'percent', c.percent, 'amount_cents', c.amount_cents, 'currency', c.currency,
                              'balance_cents', balance);
  end if;

  -- Another gift of the same plan starts when the current one ends.
  select coalesce(max(e.expires_at), now()) into since
    from public.entitlements e
   where e.user_id = uid and e.source = 'promo' and e.plan = target.id and e.status = 'active' and e.expires_at > now();
  until := since + make_interval(days => had.days);
  insert into public.entitlements (user_id, plan, source, status, starts_at, expires_at)
  values (uid, target.id, 'promo', 'active', since, until)
  returning id into eid;
  update private.promo_redemptions r set entitlement_id = eid where r.id = had.id;
  return jsonb_build_object('ok', true, 'kind', 'free', 'plan', target.id, 'days', had.days, 'until', until,
                            'balance_cents', 0);
end;
$$;
revoke all on function private.redeem_code(text, text) from public;
grant execute on function private.redeem_code(text, text) to authenticated;

create function public.redeem_code(p_code text, p_plan text default null)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.redeem_code(p_code, p_plan) $$;
revoke all on function public.redeem_code(text, text) from public, anon;
grant execute on function public.redeem_code(text, text) to authenticated;

-- For the owner, in the dashboard's SQL editor. Examples:
--   select * from private.create_codes(p_plans => '{smart}', p_days => 30);
--   select * from private.create_codes(5, '{genius}', p_days => 365, p_expires_at => '2028-03-01');
--   select * from private.create_codes(p_plans => '{smart,genius}', p_kind => 'percent', p_percent => 50,
--                                      p_offer_tag => 'half-price', p_max_uses => 100, p_code => 'LAUNCH50');
drop function private.create_codes(integer, text, text, integer, integer, integer, text, text, integer,
  timestamptz, text[], boolean, text, text);
create function private.create_codes(
  p_count integer default 1, p_plans text[] default '{smart}', p_kind text default 'free', p_days integer default null,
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
    insert into private.promo_codes (code, kind, plans, days, percent, amount_cents, currency, play_offer_tag,
                                     max_uses, expires_at, only_emails, new_accounts_only, note)
    values (made, p_kind, p_plans, p_days, p_percent, p_amount_cents, upper(p_currency), p_offer_tag, p_max_uses,
            p_expires_at, (select array_agg(lower(trim(e))) from unnest(p_emails) e), p_new_accounts_only, p_note);
    return next case when p_code is null then regexp_replace(made, '(.{4})(?=.)', '\1-', 'g') else made end;
  end loop;
end;
$$;
revoke all on function private.create_codes(integer, text[], text, integer, integer, integer, text, text, integer,
  timestamptz, text[], boolean, text, text) from public;

-- The welcome code: the first month of either plan, once per person. Changed
-- with an update of its row, for example
--   update private.promo_codes set days = 60, max_uses = 500 where code = 'WELCOME2027NOTEIT';
select private.create_codes(p_plans => '{smart,genius}', p_kind => 'percent', p_percent => 100, p_days => 30,
                            p_max_uses => 200, p_expires_at => '2028-01-01', p_code => 'WELCOME2027NOTEIT',
                            p_note => 'Welcome 2027');

-- ------------------------------------------------ what an account contains

-- Asked before a phone with notes of its own is connected, so the person can
-- choose what happens with both.
create function public.account_contents()
returns jsonb
language sql stable security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'notes', (select count(*) from public.notes n where n.user_id = (select auth.uid()) and n.deleted_at is null),
    'tasks', (select count(*) from public.tasks t where t.user_id = (select auth.uid()) and t.deleted_at is null),
    'cards', (select count(*) from public.cards c where c.user_id = (select auth.uid()) and c.deleted_at is null),
    'others', (select count(*) from public.folders f where f.user_id = (select auth.uid()) and f.deleted_at is null)
            + (select count(*) from public.counters k where k.user_id = (select auth.uid()) and k.deleted_at is null)
            + (select count(*) from public.decks d where d.user_id = (select auth.uid()) and d.deleted_at is null)
            + (select count(*) from public.tags g where g.user_id = (select auth.uid()) and g.deleted_at is null),
    'changed_at', (select max(x) from (
      select max(n.server_updated_at) x from public.notes n where n.user_id = (select auth.uid())
      union all select max(t.server_updated_at) from public.tasks t where t.user_id = (select auth.uid())) m));
$$;
revoke all on function public.account_contents() from public, anon;
grant execute on function public.account_contents() to authenticated;

-- --------------------------------------------------------- scheduled jobs

do $$
declare j record;
begin
  for j in select jobid from cron.job where jobname like 'note-it-%' loop
    perform cron.unschedule(j.jobid);
  end loop;
end $$;
select cron.schedule('nauta-digests', '*/15 * * * *', $$select private.run_job('digests')$$);
select cron.schedule('nauta-purchases', '7 * * * *', $$select private.run_job('purchases')$$);
select cron.schedule('nauta-media', '23 3 * * *', $$select private.run_job('media')$$);
