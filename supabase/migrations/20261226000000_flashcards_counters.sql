-- Note It! — v2 sync additions: flashcards (decks, cards, review log),
-- counters, and new note/task/tag columns. Same guarantees as the initial
-- schema: owner-only RLS, server-assigned server_rev, soft deletes.

-- ------------------------------------------------------- new columns
alter table public.notes
  add column if not exists kind smallint not null default 0 check (kind between 0 and 1),
  add column if not exists code_language text check (char_length(code_language) <= 40),
  add column if not exists font_size real check (font_size is null or font_size between 8 and 48),
  add column if not exists sort_order bigint not null default 0,
  add column if not exists source_capture_id text check (char_length(source_capture_id) <= 80);

alter table public.tasks
  add column if not exists urgency smallint not null default 0 check (urgency between 0 and 2);

alter table public.tags
  add column if not exists sort_order bigint not null default 0;

-- ------------------------------------------------------------ tables
create table if not exists public.decks (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 120),
  description text not null default '' check (char_length(description) <= 2000),
  color bigint not null,
  icon text not null default 'style' check (char_length(icon) <= 40),
  folder_id uuid,
  tag_ids jsonb not null default '[]'::jsonb check (jsonb_typeof(tag_ids) = 'array' and jsonb_array_length(tag_ids) <= 50),
  is_archived boolean not null default false,
  sort_order bigint not null default 0,
  new_per_day integer not null default 20 check (new_per_day between 0 and 500),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now()
);

create table if not exists public.cards (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  deck_id uuid not null,
  front text not null default '' check (octet_length(front) <= 100000),
  back text not null default '' check (octet_length(back) <= 100000),
  tag_ids jsonb not null default '[]'::jsonb check (jsonb_typeof(tag_ids) = 'array' and jsonb_array_length(tag_ids) <= 50),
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
  incorrect integer not null default 0 check (incorrect >= 0),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now()
);

-- Append-only review log (kept for statistics and future re-optimisation).
create table if not exists public.card_reviews (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  card_id uuid not null,
  deck_id uuid not null,
  rating smallint not null check (rating between 1 and 4),
  state_before smallint not null check (state_before between 0 and 3),
  reviewed_at timestamptz not null,
  due_after timestamptz not null,
  duration_ms integer check (duration_ms is null or duration_ms between 0 and 86400000),
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now()
);

create table if not exists public.counters (
  id uuid primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  description text not null default '' check (char_length(description) <= 2000),
  icon text not null default 'touch_app' check (char_length(icon) <= 40),
  color bigint not null,
  target integer check (target is null or target between 1 and 100000000),
  count integer not null default 0 check (count between 0 and 2000000000),
  step integer not null default 1 check (step between 1 and 10000),
  sort_order bigint not null default 0,
  completed_at timestamptz,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  server_rev bigint not null default 0,
  server_updated_at timestamptz not null default now()
);

-- ------------------------------------------------ indexes, triggers, RLS
do $$
declare t text;
begin
  foreach t in array array['decks', 'cards', 'card_reviews', 'counters'] loop
    execute format('create index if not exists %I on public.%I (user_id, server_rev)', t || '_user_rev_idx', t);
    execute format('drop trigger if exists %I on public.%I', t || '_sync_row', t);
    execute format(
      'create trigger %I before insert or update on public.%I for each row execute function public.tg_sync_row()',
      t || '_sync_row', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('alter table public.%I force row level security', t);
    execute format('drop policy if exists %I on public.%I', t || '_select_own', t);
    execute format('drop policy if exists %I on public.%I', t || '_insert_own', t);
    execute format('drop policy if exists %I on public.%I', t || '_update_own', t);
    execute format(
      'create policy %I on public.%I for select to authenticated using (user_id = (select auth.uid()))',
      t || '_select_own', t);
    execute format(
      'create policy %I on public.%I for insert to authenticated with check (user_id = (select auth.uid()))',
      t || '_insert_own', t);
    execute format(
      'create policy %I on public.%I for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()))',
      t || '_update_own', t);
    execute format('revoke all on public.%I from anon', t);
  end loop;
end $$;

create index if not exists cards_deck_idx on public.cards (user_id, deck_id) where deleted_at is null;

-- -------------------------------------------- push RPC: new table list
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
  if p_table not in ('folders', 'tags', 'notes', 'tasks', 'task_completions',
                     'decks', 'cards', 'card_reviews', 'counters') then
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
