-- Note It! backend, part 2: files.
--
-- A file goes to `media/<account>/<attachment>/<start of its SHA-256>`:
--   1. begin_upload() checks the plan and the space left and reserves the name;
--   2. storage accepts an upload only for a reserved name;
--   3. finish_upload() looks at what really arrived and enters it.
-- What counts against the limit is the size of the stored objects themselves,
-- never a number a device reports.
--
-- After a paid plan ends nothing is deleted: files stay and can still be
-- fetched and removed by their owner. Only adding new ones needs the plan.

insert into storage.buckets (id, name, public, file_size_limit)
values ('media', 'media', false, 52428800)
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit;

create table private.uploads (
  user_id uuid not null references auth.users (id) on delete cascade,
  attachment_id uuid not null,
  object_key text primary key,
  bytes bigint not null check (bytes > 0),
  created_at timestamptz not null default now()
);
create index uploads_user_idx on private.uploads (user_id);
alter table private.uploads enable row level security;

create function private.media_used(p_user uuid)
returns bigint
language sql stable security definer
set search_path = ''
as $$
  select coalesce(sum((o.metadata ->> 'size')::bigint), 0)::bigint
    from storage.objects o
   where o.bucket_id = 'media' and o.name like p_user::text || '/%';
$$;
revoke all on function private.media_used(uuid) from public;

create function private.begin_upload(p_id uuid, p_sha256 text, p_bytes bigint)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  plan public.plans;
  key text;
  reserved bigint;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  if p_id is null or p_sha256 !~ '^[0-9a-f]{64}$' or p_sha256 is null or coalesce(p_bytes, 0) <= 0 then
    raise exception 'bad request' using errcode = '22023';
  end if;
  if not exists (select 1 from public.attachments a where a.user_id = uid and a.id = p_id and a.deleted_at is null) then
    return jsonb_build_object('error', 'unknown');
  end if;
  plan := private.plan_of(uid);
  if plan.media_bytes = 0 then
    return jsonb_build_object('error', 'plan');
  end if;
  if p_bytes > plan.max_file_bytes then
    return jsonb_build_object('error', 'too_big', 'limit', plan.max_file_bytes);
  end if;

  -- One at a time per account, so two devices can't both take the last space.
  perform 1 from private.accounts a where a.user_id = uid for update;
  delete from private.uploads u where u.user_id = uid and u.created_at < now() - interval '1 day';
  key := uid::text || '/' || p_id::text || '/' || left(p_sha256, 32);
  select coalesce(sum(u.bytes), 0) into reserved
    from private.uploads u
   where u.user_id = uid and u.object_key <> key
     and not exists (select 1 from storage.objects o where o.bucket_id = 'media' and o.name = u.object_key);
  if private.media_used(uid) + reserved + p_bytes > plan.media_bytes then
    return jsonb_build_object('error', 'full', 'limit', plan.media_bytes);
  end if;

  insert into private.uploads (user_id, attachment_id, object_key, bytes)
  values (uid, p_id, key, p_bytes)
  on conflict (object_key) do update set bytes = excluded.bytes, created_at = now();
  return jsonb_build_object(
    'key', key,
    'stored', exists (select 1 from storage.objects o where o.bucket_id = 'media' and o.name = key));
end;
$$;

-- Returns the name of the version this one replaces, for the device to remove.
create function private.finish_upload(p_key text)
returns jsonb
language plpgsql security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  up private.uploads;
  size bigint;
  previous text;
  rev_before bigint;
  rev_now bigint;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  select * into up from private.uploads u where u.object_key = p_key and u.user_id = uid;
  if not found then
    return jsonb_build_object('error', 'unknown');
  end if;
  select (o.metadata ->> 'size')::bigint into size
    from storage.objects o where o.bucket_id = 'media' and o.name = p_key;
  if size is null then
    return jsonb_build_object('error', 'missing');
  end if;
  if size <> up.bytes then
    return jsonb_build_object('error', 'size');
  end if;
  select a.object_key, a.server_rev into previous, rev_before
    from public.attachments a where a.user_id = uid and a.id = up.attachment_id and a.deleted_at is null for update;
  if not found then
    return jsonb_build_object('error', 'unknown');
  end if;
  update public.attachments a set object_key = p_key where a.user_id = uid and a.id = up.attachment_id
    returning a.server_rev into rev_now;
  delete from private.uploads u where u.object_key = p_key;
  -- The device that sent the file already has the row under its new number.
  return jsonb_build_object('ok', true, 'replaces', case when previous <> p_key then previous end,
                            'from', rev_before, 'rev', rev_now);
end;
$$;

create function private.upload_reserved(p_name text)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from private.uploads u
     where u.object_key = p_name and u.user_id = (select auth.uid()) and u.created_at > now() - interval '1 day');
$$;

revoke all on function private.begin_upload(uuid, text, bigint), private.finish_upload(text),
  private.upload_reserved(text) from public;
grant execute on function private.begin_upload(uuid, text, bigint), private.finish_upload(text),
  private.upload_reserved(text) to authenticated;

create function public.begin_upload(p_id uuid, p_sha256 text, p_bytes bigint)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.begin_upload(p_id, p_sha256, p_bytes) $$;

create function public.finish_upload(p_key text)
returns jsonb language sql security invoker set search_path = ''
as $$ select private.finish_upload(p_key) $$;

revoke all on function public.begin_upload(uuid, text, bigint), public.finish_upload(text) from public, anon;
grant execute on function public.begin_upload(uuid, text, bigint), public.finish_upload(text) to authenticated;

create policy media_read_own on storage.objects for select to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy media_add_reserved on storage.objects for insert to authenticated
  with check (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text and private.upload_reserved(name));
create policy media_remove_own on storage.objects for delete to authenticated
  using (bucket_id = 'media' and (storage.foldername(name))[1] = (select auth.uid())::text);
-- No update policy: a changed file is a new object.

-- ------------------------------------------------------------ the account

-- Plan, limits and use, for the account screen.
create function private.account_state()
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
      select jsonb_build_object('plan', e.plan, 'source', e.source, 'status', e.status, 'auto_renews', e.auto_renews,
                                'expires_at', e.expires_at, 'is_test', e.is_test)
        from public.entitlements e join public.plans q on q.id = e.plan
       where e.user_id = uid and e.status not in ('pending', 'replaced')
       order by (e.status in ('active', 'grace', 'canceled') and e.expires_at > now()) desc, q.rank desc, e.expires_at desc
       limit 1));
end;
$$;
revoke all on function private.account_state() from public;
grant execute on function private.account_state() to authenticated;

create function public.account_state()
returns jsonb language sql stable security invoker set search_path = ''
as $$ select private.account_state() $$;
revoke all on function public.account_state() from public, anon;
grant execute on function public.account_state() to authenticated;
