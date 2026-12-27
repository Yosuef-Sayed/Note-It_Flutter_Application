-- Note It! backend, part 1: accounts, plans and the synced tables.
--
-- The app works without any of this. For people who sign in, every synced
-- table here
--   * belongs to one account: the key is (user_id, id) and row level security
--     only ever shows and changes a person's own rows;
--   * is numbered by `server_rev`, a counter per account. The counter's row
--     stays locked until a change is committed, so changes of one account
--     become visible in the order of their numbers and a device that asks
--     "what is newer than n?" can't miss one;
--   * keeps deleted rows as tombstones, so other devices hear about it. Their
--     contents are wiped at once.
--
-- Things nobody may reach through the API live in the schema `private`.

create extension if not exists pgcrypto with schema extensions;

create schema if not exists private;
revoke all on schema private from public;
-- Needed to run the few functions granted below; tables stay closed.
grant usage on schema private to authenticated, service_role;

-- ------------------------------------------------------------------- plans

create table public.plans (
  id text primary key,
  rank smallint not null unique,
  text_bytes bigint not null,
  media_bytes bigint not null,
  max_file_bytes bigint not null,
  play_product_id text unique,
  app_store_product_id text unique
);
comment on table public.plans is 'Limits of each plan. The app shows its own copy; this one is enforced.';

insert into public.plans (id, rank, text_bytes, media_bytes, max_file_bytes, play_product_id, app_store_product_id) values
  ('basic',  0,   26214400,           0,        0, null,            null),
  ('smart',  1,  262144000,  2147483648, 26214400, 'noteit_smart',  'noteit_smart'),
  ('genius', 2, 1073741824, 10737418240, 52428800, 'noteit_genius', 'noteit_genius');

alter table public.plans enable row level security;
create policy plans_read on public.plans for select to authenticated using (true);
revoke all on public.plans from anon, authenticated;
grant select on public.plans to authenticated;

-- What gives an account a plan, and until when. Written only by the billing
-- and promo code functions; people can read their own.
create table public.entitlements (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  plan text not null references public.plans (id),
  source text not null check (source in ('google_play', 'app_store', 'promo')),
  -- canceled: paid until expires_at, won't renew. replaced: another purchase
  -- took over (upgrade or downgrade).
  status text not null check (status in ('pending', 'active', 'grace', 'canceled', 'on_hold', 'paused', 'expired', 'revoked', 'replaced')),
  auto_renews boolean not null default false,
  is_test boolean not null default false,
  starts_at timestamptz not null default now(),
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index entitlements_user_idx on public.entitlements (user_id, expires_at desc);

alter table public.entitlements enable row level security;
create policy entitlements_read_own on public.entitlements
  for select to authenticated using (user_id = (select auth.uid()));
revoke all on public.entitlements from anon, authenticated;
grant select on public.entitlements to authenticated;

-- The plan an account is on right now. Nothing has to run for it to end: once
-- the last entitlement is over, the answer is simply 'basic' again.
-- A subscription that renews gets 12 hours for the store's message to arrive.
create function private.plan_of(p_user uuid)
returns public.plans
language sql stable security definer
set search_path = ''
as $$
  select p from public.plans p
   where p.id = coalesce(
     (select e.plan
        from public.entitlements e
        join public.plans q on q.id = e.plan
       where e.user_id = p_user
         and e.status in ('active', 'grace', 'canceled')
         and e.starts_at <= now()
         and e.expires_at + case when e.auto_renews then interval '12 hours' else interval '0' end > now()
       order by q.rank desc
       limit 1),
     'basic');
$$;
revoke all on function private.plan_of(uuid) from public;

-- ---------------------------------------------------------------- accounts

create table private.accounts (
  user_id uuid primary key references auth.users (id) on delete cascade,
  rev bigint not null default 0,
  text_bytes bigint not null default 0,
  created_at timestamptz not null default now()
) with (fillfactor = 60);
alter table private.accounts enable row level security;

-- Runs before every insert and update of a synced row. Its argument holds the
-- empty values that replace the contents of a deleted row.
create function private.tg_sync_row()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  grown bigint;
  total bigint;
begin
  if tg_op = 'INSERT' then
    new.user_id := coalesce((select auth.uid()), new.user_id);
  elsif new.user_id is distinct from old.user_id or new.id is distinct from old.id then
    raise exception 'a row cannot change hands' using errcode = '42501';
  end if;
  if new.deleted_at is not null then
    new := jsonb_populate_record(new, tg_argv[0]::jsonb);
  end if;

  new.bytes := octet_length((to_jsonb(new) - array['bytes', 'user_id', 'server_rev', 'server_updated_at'])::text);
  new.server_updated_at := now();
  grown := new.bytes - case when tg_op = 'UPDATE' then old.bytes else 0 end;

  insert into private.accounts as a (user_id, rev, text_bytes)
  values (new.user_id, 1, greatest(grown, 0))
  on conflict (user_id) do update
    set rev = a.rev + 1, text_bytes = greatest(a.text_bytes + grown, 0)
  returning a.rev, a.text_bytes into new.server_rev, total;

  -- Over the limit (after a plan ended, say) everything stays and can be
  -- read, made smaller and deleted. Only adding more is refused.
  if grown > 0 and total > (private.plan_of(new.user_id)).text_bytes then
    raise exception 'the plan''s storage is full' using errcode = 'NI001';
  end if;
  return new;
end;
$$;
revoke all on function private.tg_sync_row() from public;

-- ------------------------------------------------------------ synced tables
-- The columns every one of them shares are added further down.

create table public.folders (
  id uuid not null,
  name text not null check (char_length(name) between 1 and 80),
  color bigint not null,
  icon text not null default 'folder' check (char_length(icon) <= 40),
  kind smallint not null default 2 check (kind between 0 and 15),
  lock smallint not null default 0 check (lock between 0 and 2),
  sort_order bigint not null default 0
);

create table public.tags (
  id uuid not null,
  name text not null check (char_length(name) between 1 and 40),
  color bigint not null,
  sort_order bigint not null default 0
);

create table public.notes (
  id uuid not null,
  title text not null default '' check (char_length(title) <= 2000),
  body text not null default '' check (octet_length(body) <= 4000000),
  plain_text text not null default '' check (octet_length(plain_text) <= 2000000),
  -- A private note: title, body and text encrypted on the device. The server
  -- never has the key and refuses to store the readable version next to it.
  cipher text check (octet_length(cipher) <= 9000000),
  vault_id uuid,
  lock smallint not null default 0 check (lock between 0 and 2),
  folder_id uuid,
  tag_ids jsonb not null default '[]' check (jsonb_typeof(tag_ids) = 'array' and jsonb_array_length(tag_ids) <= 50),
  tint bigint not null default 0 check (tint >= 0),
  is_pinned boolean not null default false,
  is_favorite boolean not null default false,
  is_archived boolean not null default false,
  source smallint not null default 0 check (source between 0 and 15),
  kind smallint not null default 0 check (kind between 0 and 15),
  code_language text check (char_length(code_language) <= 40),
  font_size real check (font_size between 6 and 72),
  card_style text check (char_length(card_style) <= 40),
  card_color bigint,
  sort_order bigint not null default 0,
  source_capture_id text check (char_length(source_capture_id) <= 80),
  trashed_at timestamptz,
  constraint notes_cipher_alone check (cipher is null or (title = '' and body = '' and plain_text = '' and vault_id is not null))
);

create table public.tasks (
  id uuid not null,
  title text not null check (char_length(title) <= 2000),
  notes text not null default '' check (octet_length(notes) <= 200000),
  kind smallint not null default 0 check (kind between 0 and 15),
  priority smallint not null default 0 check (priority between 0 and 15),
  urgency smallint not null default 0 check (urgency between 0 and 15),
  due_date date,
  due_minute smallint check (due_minute between 0 and 1439),
  is_deadline boolean not null default false,
  when_phrase text check (char_length(when_phrase) <= 200),
  -- -1 = asked for no reminder.
  reminder_minutes_before integer check (reminder_minutes_before between -1 and 525600),
  -- Wall-clock time wherever the person is, so it has no time zone.
  remind_at text check (remind_at ~ '^\d{4}-\d\d-\d\dT\d\d:\d\d$'),
  is_done boolean not null default false,
  completed_at timestamptz,
  folder_id uuid,
  tag_ids jsonb not null default '[]' check (jsonb_typeof(tag_ids) = 'array' and jsonb_array_length(tag_ids) <= 50),
  parent_id uuid,
  sort_order bigint not null default 0,
  recurrence jsonb check (jsonb_typeof(recurrence) = 'object'),
  planned_for date,
  source_capture_id text check (char_length(source_capture_id) <= 80),
  trashed_at timestamptz
);

create table public.task_completions (
  id uuid not null,
  task_id uuid not null,
  occurrence_date date not null,
  completed_at timestamptz not null
);

create table public.decks (
  id uuid not null,
  name text not null check (char_length(name) between 1 and 120),
  description text not null default '' check (char_length(description) <= 2000),
  color bigint not null,
  icon text not null default 'style' check (char_length(icon) <= 40),
  folder_id uuid,
  tag_ids jsonb not null default '[]' check (jsonb_typeof(tag_ids) = 'array' and jsonb_array_length(tag_ids) <= 50),
  is_archived boolean not null default false,
  sort_order bigint not null default 0,
  new_per_day integer not null default 20 check (new_per_day between 0 and 10000)
);

create table public.cards (
  id uuid not null,
  deck_id uuid not null,
  front text not null default '' check (octet_length(front) <= 100000),
  back text not null default '' check (octet_length(back) <= 100000),
  tag_ids jsonb not null default '[]' check (jsonb_typeof(tag_ids) = 'array' and jsonb_array_length(tag_ids) <= 50),
  sort_order bigint not null default 0,
  is_suspended boolean not null default false,
  fsrs_state smallint not null default 1 check (fsrs_state between 1 and 3),
  step integer,
  stability double precision,
  difficulty double precision,
  due timestamptz not null,
  last_review timestamptz,
  reps integer not null default 0 check (reps >= 0),
  lapses integer not null default 0 check (lapses >= 0),
  correct integer not null default 0 check (correct >= 0),
  incorrect integer not null default 0 check (incorrect >= 0)
);

create table public.card_reviews (
  id uuid not null,
  card_id uuid not null,
  deck_id uuid not null,
  rating smallint not null check (rating between 1 and 4),
  state_before smallint not null check (state_before between 0 and 3),
  reviewed_at timestamptz not null,
  due_after timestamptz not null,
  duration_ms integer check (duration_ms between 0 and 86400000)
);

create table public.counters (
  id uuid not null,
  name text not null check (char_length(name) between 1 and 80),
  description text not null default '' check (char_length(description) <= 2000),
  icon text not null default 'touch_app' check (char_length(icon) <= 40),
  color bigint not null,
  target integer check (target >= 1),
  count integer not null default 0,
  step integer not null default 1 check (step >= 1),
  sort_order bigint not null default 0,
  completed_at timestamptz
);

-- Names and places of attached files. The files themselves need a plan with
-- media sync; `object_key` says where one is stored and only
-- finish_upload() sets it.
create table public.attachments (
  id uuid not null,
  file_name text not null check (char_length(file_name) <= 2000),
  mime_type text not null check (char_length(mime_type) <= 255),
  size_bytes bigint not null check (size_bytes >= 0),
  sha256 text not null check (char_length(sha256) <= 64),
  owner_type smallint not null default 2 check (owner_type between 0 and 15),
  owner_id uuid,
  is_encrypted boolean not null default false,
  grid_x integer,
  grid_y integer,
  grid_w integer not null default 2,
  grid_h integer not null default 2,
  sort_order bigint not null default 0,
  object_key text check (char_length(object_key) <= 200)
);

do $$
declare
  t text;
  -- What is left of a deleted row's contents.
  wiped constant jsonb := '{
    "folders": {"name": "-"},
    "tags": {"name": "-"},
    "notes": {"title": "", "body": "", "plain_text": "", "cipher": null, "tag_ids": [], "source_capture_id": null},
    "tasks": {"title": "", "notes": "", "when_phrase": null, "tag_ids": [], "recurrence": null, "source_capture_id": null},
    "task_completions": {},
    "decks": {"name": "-", "description": "", "tag_ids": []},
    "cards": {"front": "", "back": "", "tag_ids": []},
    "card_reviews": {},
    "counters": {"name": "-", "description": ""},
    "attachments": {"file_name": "", "sha256": ""}
  }';
begin
  for t in select jsonb_object_keys(wiped) loop
    execute format($f$
      alter table public.%1$I
        add column user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
        add column created_at timestamptz not null,
        add column updated_at timestamptz not null,
        add column deleted_at timestamptz,
        add column server_rev bigint not null default 0,
        add column server_updated_at timestamptz not null default now(),
        add column bytes integer not null default 0,
        add primary key (user_id, id);
      create unique index %2$I on public.%1$I (user_id, server_rev);
      create trigger sync_row before insert or update on public.%1$I
        for each row execute function private.tg_sync_row(%6$L);
      alter table public.%1$I enable row level security;
      create policy %3$I on public.%1$I for select to authenticated using (user_id = (select auth.uid()));
      create policy %4$I on public.%1$I for insert to authenticated with check (user_id = (select auth.uid()));
      create policy %5$I on public.%1$I for update to authenticated
        using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
      revoke all on public.%1$I from anon, authenticated;
      grant select on public.%1$I to authenticated;
    $f$, t, t || '_rev_idx', t || '_read_own', t || '_add_own', t || '_change_own', wiped -> t);
    -- Everything except the columns the server fills in. There is no way to
    -- delete a row through the API: devices send tombstones.
    execute (
      select format('grant insert (%1$s), update (%1$s) on public.%2$I to authenticated',
                    string_agg(quote_ident(attname), ', '), t)
        from pg_attribute
       where attrelid = format('public.%I', t)::regclass and attnum > 0 and not attisdropped
         and attname not in ('user_id', 'server_rev', 'server_updated_at', 'bytes', 'object_key'));
  end loop;
end $$;

-- A lock without encryption must never reach the server.
alter table public.notes add constraint notes_locked_is_encrypted
  check (lock = 0 or cipher is not null or deleted_at is not null);

create index tasks_due_idx on public.tasks (user_id, due_date)
  where deleted_at is null and trashed_at is null and not is_done;

-- ---------------------------------------------------------- pushing changes

-- Applies a batch of rows from a device:
--   unknown id                   -> added
--   base_rev = the row's number  -> changed
--   anything else                -> conflict; the current row goes back
-- Runs with the caller's rights, so row level security applies throughout.
-- Keys a (perhaps older) app doesn't send keep their value.
create function public.push_changes(p_table text, p_rows jsonb)
returns jsonb
language plpgsql security invoker
set search_path = ''
as $$
declare
  known text[];
  cols text;
  r jsonb;
  rid uuid;
  base bigint;
  cur_rev bigint;
  cur_row jsonb;
  new_rev bigint;
  applied jsonb := '[]';
  conflicts jsonb := '[]';
  rejected jsonb := '[]';
begin
  if (select auth.uid()) is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if p_table not in ('folders', 'tags', 'notes', 'tasks', 'task_completions', 'decks', 'cards',
                     'card_reviews', 'counters', 'attachments') then
    raise exception 'unknown table' using errcode = '22023';
  end if;
  if jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 200 then
    raise exception 'bad batch' using errcode = '22023';
  end if;

  select array_agg(a.attname::text) into known
    from pg_catalog.pg_attribute a
   where a.attrelid = format('public.%I', p_table)::regclass and a.attnum > 0 and not a.attisdropped
     and a.attname not in ('id', 'user_id', 'server_rev', 'server_updated_at', 'bytes', 'object_key');

  for r in select * from jsonb_array_elements(p_rows) loop
    begin
      rid := (r ->> 'id')::uuid;
      base := coalesce((r ->> 'base_rev')::bigint, 0);
      select string_agg(format('%I', k), ', ') into cols from unnest(known) k where r ? k;
      cur_rev := null;
      new_rev := null;
      execute format('select t.server_rev from public.%I t where t.id = $1 and t.user_id = $2', p_table)
        into cur_rev using rid, (select auth.uid());

      if cur_rev is null then
        execute format(
          'insert into public.%1$I (id, %2$s) select $1, %2$s from jsonb_populate_record(null::public.%1$I, $2) returning server_rev',
          p_table, cols) into new_rev using rid, r;
      elsif cur_rev = base then
        execute format(
          'update public.%1$I t set (%2$s) = (select %2$s from jsonb_populate_record(null::public.%1$I, $2)) where t.id = $1 and t.user_id = $3 and t.server_rev = $4 returning t.server_rev',
          p_table, cols) into new_rev using rid, r, (select auth.uid()), base;
      end if;

      if new_rev is null then
        execute format('select to_jsonb(t) - ''bytes'' from public.%I t where t.id = $1 and t.user_id = $2', p_table)
          into cur_row using rid, (select auth.uid());
        conflicts := conflicts || jsonb_build_object('id', rid, 'server', cur_row);
      else
        applied := applied || jsonb_build_object('id', rid, 'rev', new_rev);
      end if;
    exception
      when sqlstate 'NI001' then
        rejected := rejected || jsonb_build_object('id', r ->> 'id', 'code', 'full');
      when data_exception or integrity_constraint_violation or insufficient_privilege then
        rejected := rejected || jsonb_build_object('id', r ->> 'id', 'code', sqlstate);
    end;
  end loop;

  return jsonb_build_object('applied', applied, 'conflicts', conflicts, 'rejected', rejected);
end;
$$;
revoke all on function public.push_changes(text, jsonb) from public, anon;
grant execute on function public.push_changes(text, jsonb) to authenticated;

-- ----------------------------------------------- profile and private space

create function private.tg_profile()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  perform now() at time zone new.timezone; -- refuses a zone that doesn't exist
  new.updated_at := now();
  return new;
end;
$$;
revoke all on function private.tg_profile() from public;

create table public.profiles (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 80),
  locale text not null default 'en' check (locale in ('en', 'ar')),
  timezone text not null default 'UTC' check (char_length(timezone) <= 64),
  email_daily boolean not null default false,
  email_overdue boolean not null default false,
  daily_minute smallint not null default 480 check (daily_minute between 0 and 1439),
  last_digest_on date,
  updated_at timestamptz not null default now()
);
create trigger profile before insert or update on public.profiles
  for each row execute function private.tg_profile();
create index profiles_digest_idx on public.profiles (user_id) where email_daily or email_overdue;

-- The key to a person's private notes, wrapped by their recovery code. Without
-- that code, which only they have, it opens nothing.
create table public.vaults (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  id uuid not null,
  v smallint not null default 1,
  recovery_salt text not null check (char_length(recovery_salt) <= 100),
  recovery text not null check (char_length(recovery) <= 400),
  updated_at timestamptz not null default now()
);

do $$
declare t text;
begin
  foreach t in array array['profiles', 'vaults'] loop
    execute format($f$
      alter table public.%1$I enable row level security;
      create policy %2$I on public.%1$I for select to authenticated using (user_id = (select auth.uid()));
      create policy %3$I on public.%1$I for insert to authenticated with check (user_id = (select auth.uid()));
      create policy %4$I on public.%1$I for update to authenticated
        using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
      revoke all on public.%1$I from anon, authenticated;
      grant select on public.%1$I to authenticated;
    $f$, t, t || '_read_own', t || '_add_own', t || '_change_own');
  end loop;
end $$;
grant insert (user_id, display_name, locale, timezone, email_daily, email_overdue, daily_minute),
      update (user_id, display_name, locale, timezone, email_daily, email_overdue, daily_minute)
  on public.profiles to authenticated;
grant insert (user_id, id, v, recovery_salt, recovery, updated_at),
      update (user_id, id, v, recovery_salt, recovery, updated_at)
  on public.vaults to authenticated;
