-- Note It! backend, part 4: what the scheduled Edge Function works from.
-- All of it is for the service role only.

create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

-- People whose morning email is due: it is past their chosen time where they
-- are and today's hasn't gone out. Repeating tasks come with their rule; the
-- function works out whether today is one of their days.
create function public.srv_digests_due(p_limit integer default 50)
returns table (user_id uuid, email text, display_name text, locale text, today date,
               wants_daily boolean, wants_overdue boolean, tasks jsonb)
language sql stable security definer
set search_path = ''
as $$
  select p.user_id, u.email::text, p.display_name, p.locale, l.today, p.email_daily, p.email_overdue,
         coalesce((
           select jsonb_agg(jsonb_build_object(
                    'title', left(t.title, 200), 'due', t.due_date, 'minute', t.due_minute, 'kind', t.kind,
                    'recurrence', t.recurrence,
                    'done', t.recurrence is not null and exists (
                      select 1 from public.task_completions c
                       where c.user_id = t.user_id and c.task_id = t.id and c.occurrence_date = l.today and c.deleted_at is null))
                    order by t.due_date, t.due_minute nulls last)
             from (select * from public.tasks t
                    where t.user_id = p.user_id and t.deleted_at is null and t.trashed_at is null and not t.is_done
                      and t.parent_id is null and t.due_date <= l.today
                    order by t.due_date desc limit 200) t), '[]')
    from public.profiles p
    join auth.users u on u.id = p.user_id and u.email_confirmed_at is not null
    cross join lateral (select (now() at time zone p.timezone)::date as today,
                               extract(hour from now() at time zone p.timezone) * 60
                                 + extract(minute from now() at time zone p.timezone) as minute) l
   where (p.email_daily or p.email_overdue)
     and l.minute >= p.daily_minute
     and p.last_digest_on is distinct from l.today
   order by p.last_digest_on nulls first
   limit least(p_limit, 200);
$$;

create function public.srv_digest_sent(p_user uuid, p_day date)
returns void language sql security definer set search_path = ''
as $$ update public.profiles p set last_digest_on = p_day where p.user_id = p_user $$;

-- Stored files no attachment refers to any more.
create function public.srv_orphan_media(p_limit integer default 200)
returns setof text
language sql stable security definer
set search_path = ''
as $$
  select o.name from storage.objects o
   where o.bucket_id = 'media' and o.created_at < now() - interval '2 days'
     and not exists (select 1 from public.attachments a where a.object_key = o.name and a.deleted_at is null)
     and not exists (select 1 from private.uploads u where u.object_key = o.name)
   limit least(p_limit, 1000);
$$;
create index attachments_object_idx on public.attachments (object_key) where object_key is not null;

create function public.srv_media_of(p_user uuid, p_limit integer default 500)
returns setof text
language sql stable security definer
set search_path = ''
as $$
  select o.name from storage.objects o
   where o.bucket_id = 'media' and o.name like p_user::text || '/%'
   limit least(p_limit, 1000);
$$;

-- The scheduler and the function share a random secret made here and kept in
-- the vault; nobody has to see or copy it.
do $$
begin
  if not exists (select 1 from vault.secrets where name = 'jobs_secret') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'jobs_secret',
                                'Sent by pg_cron to the Edge Function "jobs"');
  end if;
end $$;

create function public.srv_is_scheduler(p_secret text)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (select 1 from vault.decrypted_secrets s
                  where s.name = 'jobs_secret' and char_length(p_secret) = 64 and s.decrypted_secret = p_secret);
$$;

-- Calls the function `jobs`. The project's address is stored once with
--   select vault.create_secret('https://<ref>.supabase.co', 'project_url');
create function private.run_job(p_job text)
returns void
language plpgsql security definer
set search_path = ''
as $$
declare
  base text := (select s.decrypted_secret from vault.decrypted_secrets s where s.name = 'project_url');
begin
  if base is null then
    return; -- not set up
  end if;
  perform net.http_post(
    url := base || '/functions/v1/jobs',
    headers := jsonb_build_object('content-type', 'application/json', 'x-jobs-secret',
      (select s.decrypted_secret from vault.decrypted_secrets s where s.name = 'jobs_secret')),
    body := jsonb_build_object('job', p_job),
    timeout_milliseconds := 60000);
end;
$$;
revoke all on function private.run_job(text) from public;

select cron.schedule('note-it-digests', '*/15 * * * *', $$select private.run_job('digests')$$);
select cron.schedule('note-it-purchases', '7 * * * *', $$select private.run_job('purchases')$$);
select cron.schedule('note-it-media', '23 3 * * *', $$select private.run_job('media')$$);

do $$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p
            where p.pronamespace = 'public'::regnamespace and p.proname like 'srv\_%' loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end $$;
