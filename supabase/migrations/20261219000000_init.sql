-- Note It! — initial schema
-- Offline-first sync backend. Every user-data table:
--   * is owned by auth.uid() (RLS on, no cross-user access),
--   * carries a server-assigned monotonically increasing `server_rev`
--     (pull cursor + optimistic-concurrency base),
--   * uses tombstones (`deleted_at`) so deletes sync to other devices.

create extension if not exists pgcrypto with schema extensions;

create sequence if not exists public.sync_rev_seq;

-- Assigns server_rev, pins ownership and forbids changing it.
create or replace function public.tg_sync_row()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.user_id := (select auth.uid());
  elsif new.user_id is distinct from old.user_id then
    raise exception 'ownership cannot change' using errcode = '42501';
  end if;
  new.server_rev := nextval('public.sync_rev_seq');
  new.server_updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------- tables

create table public.folders (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  color bigint not null,
  icon text not null default 'folder' check (char_length(icon) <= 40),
  kind smallint not null default 2 check (kind between 0 and 2),
  sort_order bigint not null default 0,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now()
);

create table public.tags (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  color bigint not null,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now()
);

create table public.notes (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  title text not null default '' check (char_length(title) <= 2000),
  body text not null default '' check (octet_length(body) <= 4000000),
  plain_text text not null default '' check (octet_length(plain_text) <= 2000000),
  folder_id uuid,
  tag_ids jsonb not null default '[]'::jsonb check (jsonb_typeof(tag_ids) = 'array' and jsonb_array_length(tag_ids) <= 50),
  tint smallint not null default 0 check (tint between 0 and 7),
  is_pinned boolean not null default false,
  is_favorite boolean not null default false,
  is_archived boolean not null default false,
  source smallint not null default 0 check (source between 0 and 3),
  trashed_at timestamptz,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now()
);

create table public.tasks (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  title text not null check (char_length(title) <= 2000),
  notes text not null default '' check (octet_length(notes) <= 200000),
  priority smallint not null default 0 check (priority between 0 and 3),
  due_date date,
  due_minute smallint check (due_minute between 0 and 1439),
  reminder_minutes_before integer check (reminder_minutes_before between 0 and 43200),
  is_done boolean not null default false,
  completed_at timestamptz,
  folder_id uuid,
  tag_ids jsonb not null default '[]'::jsonb check (jsonb_typeof(tag_ids) = 'array' and jsonb_array_length(tag_ids) <= 50),
  parent_id uuid,
  sort_order bigint not null default 0,
  recurrence jsonb check (recurrence is null or jsonb_typeof(recurrence) = 'object'),
  planned_for date,
  source_capture_id text check (char_length(source_capture_id) <= 80),
  trashed_at timestamptz,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now()
);

create table public.task_completions (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  task_id uuid not null,
  occurrence_date date not null,
  completed_at timestamptz not null,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now(),
  unique (user_id, task_id, occurrence_date)
);

-- Paid media sync entitlement. Written only by Edge Functions (service
-- role) after store verification; users can only read their own row.
create table public.entitlements (
  user_id uuid not null references auth.users (id) on delete cascade,
  product text not null check (product in ('media_sync')),
  active boolean not null default true,
  platform text not null check (platform in ('android', 'ios')),
  store_transaction_id text not null,
  purchased_at timestamptz not null default now(),
  verified_at timestamptz not null default now(),
  primary key (user_id, product),
  unique (platform, store_transaction_id)
);

-- Optional email reminders (opt-in, per user).
create table public.notification_prefs (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  email_daily boolean not null default false,
  email_overdue boolean not null default false,
  timezone text not null default 'UTC' check (char_length(timezone) <= 64),
  daily_minute smallint not null default 480 check (daily_minute between 0 and 1439),
  locale text not null default 'en' check (locale in ('en', 'ar')),
  last_daily_sent date,
  updated_at timestamptz not null default now()
);

-- ------------------------------------------------------- indexes, triggers

do $$
declare t text;
begin
  foreach t in array array['folders', 'tags', 'notes', 'tasks', 'task_completions'] loop
    execute format('create index %I on public.%I (user_id, server_rev)', t || '_user_rev_idx', t);
    execute format(
      'create trigger %I before insert or update on public.%I for each row execute function public.tg_sync_row()',
      t || '_sync_row', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('alter table public.%I force row level security', t);
    execute format(
      'create policy %I on public.%I for select to authenticated using (user_id = (select auth.uid()))',
      t || '_select_own', t);
    execute format(
      'create policy %I on public.%I for insert to authenticated with check (user_id = (select auth.uid()))',
      t || '_insert_own', t);
    execute format(
      'create policy %I on public.%I for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))',
      t || '_update_own', t);
    -- No DELETE policy: clients soft-delete; hard deletes happen through
    -- account deletion (cascade) with the service role.
  end loop;
end $$;

create index tasks_due_idx on public.tasks (user_id, due_date) where deleted_at is null and is_done = false;

alter table public.entitlements enable row level security;
alter table public.entitlements force row level security;
create policy entitlements_select_own on public.entitlements
  for select to authenticated using (user_id = (select auth.uid()));

alter table public.notification_prefs enable row level security;
alter table public.notification_prefs force row level security;
create policy prefs_select_own on public.notification_prefs
  for select to authenticated using (user_id = (select auth.uid()));
create policy prefs_insert_own on public.notification_prefs
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy prefs_update_own on public.notification_prefs
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Anonymous role gets nothing.
revoke all on public.folders, public.tags, public.notes, public.tasks, public.task_completions,
  public.entitlements, public.notification_prefs from anon;
revoke insert, update, delete on public.entitlements from authenticated;

-- ------------------------------------------------------------ push RPC

-- Applies a batch of client rows with optimistic concurrency:
--   new id                          → insert
--   base_rev = current server_rev   → update
--   otherwise                       → conflict (current server row returned)
-- SECURITY INVOKER: RLS applies to every statement; ownership is forced by
-- the trigger. Unknown keys are ignored by jsonb_populate_record.
create or replace function public.push_changes(p_table text, p_rows jsonb)
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  r jsonb;
  rid uuid;
  cur_rev bigint;
  cur_row jsonb;
  new_rev bigint;
  cols text;
  applied jsonb := '[]'::jsonb;
  conflicts jsonb := '[]'::jsonb;
  rejected jsonb := '[]'::jsonb;
begin
  if (select auth.uid()) is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if p_table not in ('folders', 'tags', 'notes', 'tasks', 'task_completions') then
    raise exception 'invalid table' using errcode = '22023';
  end if;
  if jsonb_typeof(p_rows) <> 'array' or jsonb_array_length(p_rows) > 200 then
    raise exception 'invalid batch' using errcode = '22023';
  end if;

  select string_agg(format('%I', c.column_name), ', ' order by c.ordinal_position)
    into cols
    from information_schema.columns c
   where c.table_schema = 'public' and c.table_name = p_table
     and c.column_name not in ('id', 'user_id', 'server_rev', 'server_updated_at');

  for r in select * from jsonb_array_elements(p_rows) loop
    begin
      rid := (r ->> 'id')::uuid;
      execute format('select server_rev, to_jsonb(t) from public.%I t where id = $1', p_table)
        into cur_rev, cur_row using rid;

      if cur_rev is null then
        execute format(
          'insert into public.%1$I (id, %2$s) select $1, %2$s from jsonb_populate_record(null::public.%1$I, $2) returning server_rev',
          p_table, cols) into new_rev using rid, r;
        applied := applied || jsonb_build_object('id', rid, 'rev', new_rev);
      elsif cur_rev = coalesce((r ->> 'base_rev')::bigint, -1) then
        execute format(
          'update public.%1$I t set (%2$s) = (select %2$s from jsonb_populate_record(null::public.%1$I, $2)) where t.id = $1 returning server_rev',
          p_table, cols) into new_rev using rid, r;
        applied := applied || jsonb_build_object('id', rid, 'rev', new_rev);
      else
        conflicts := conflicts || jsonb_build_object('id', rid, 'server', cur_row);
      end if;
    exception
      when unique_violation or check_violation or not_null_violation or invalid_text_representation
        or datetime_field_overflow or insufficient_privilege then
        rejected := rejected || jsonb_build_object('id', r ->> 'id', 'code', sqlstate);
    end;
  end loop;

  return jsonb_build_object('applied', applied, 'conflicts', conflicts, 'rejected', rejected);
end;
$$;

revoke all on function public.push_changes(text, jsonb) from public, anon;
grant execute on function public.push_changes(text, jsonb) to authenticated;

-- ------------------------------------------------------- media storage

-- Private bucket; objects live under "<user_id>/…". Access requires an
-- active, server-verified media_sync entitlement.
insert into storage.buckets (id, name, public, file_size_limit)
values ('media', 'media', false, 104857600)
on conflict (id) do nothing;

create or replace function public.has_media_entitlement()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.entitlements e
     where e.user_id = (select auth.uid()) and e.product = 'media_sync' and e.active
  );
$$;
revoke all on function public.has_media_entitlement() from public, anon;
grant execute on function public.has_media_entitlement() to authenticated;

create policy media_read_own on storage.objects for select to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text and public.has_media_entitlement());
create policy media_insert_own on storage.objects for insert to authenticated
  with check (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text and public.has_media_entitlement());
create policy media_update_own on storage.objects for update to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text and public.has_media_entitlement());
create policy media_delete_own on storage.objects for delete to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text and public.has_media_entitlement());
