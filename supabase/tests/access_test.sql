-- Who may do what, tried out as the people themselves would.
\set A '''aaaaaaaa-0000-4000-8000-000000000001'''
\set B '''bbbbbbbb-0000-4000-8000-000000000002'''
insert into auth.users (id, email, email_confirmed_at, created_at) values
  (:A, 'a@example.com', now(), now() - interval '100 days'),
  (:B, 'b@example.com', now(), now());

create schema t;
grant usage on schema t to authenticated, anon, service_role;
create function t.is(got anyelement, want anyelement, what text) returns void language plpgsql as $$
begin
  if got is distinct from want then raise exception 'FAILED: % (got %, expected %)', what, got, want; end if;
  raise notice 'ok  %', what;
end $$;
-- Runs a statement that must fail with the given code.
create function t.refused(stmt text, code text, what text) returns void language plpgsql as $$
begin
  begin
    execute stmt;
  exception when others then
    if sqlstate <> code then raise exception 'FAILED: % (error % %, expected %)', what, sqlstate, sqlerrm, code; end if;
    raise notice 'ok  %', what;
    return;
  end;
  raise exception 'FAILED: % (was allowed)', what;
end $$;
create function t.as_user(who uuid) returns void language sql as $$
  select set_config('role', 'authenticated', false), set_config('request.jwt.claims', json_build_object('sub', who)::text, false) $$;
create function t.note(id text, body text, base int default 0, more jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_array(jsonb_build_object('id', id, 'base_rev', base, 'title', 't', 'body', body,
    'created_at', now(), 'updated_at', now()) || more) $$;
grant execute on all functions in schema t to public;

\o /dev/null
\echo -- signed out
set role anon;
select t.refused('select * from public.notes', '42501', 'a stranger cannot read notes');
select t.refused('select * from public.plans', '42501', 'a stranger cannot read plans');
select t.refused($$select public.push_changes('notes', '[]')$$, '42501', 'a stranger cannot push');
select t.refused($$select public.srv_is_scheduler('x')$$, '42501', 'a stranger cannot call server functions');
select t.refused('select * from private.store_products', '42501', 'a stranger cannot reach private');
reset role;

\echo -- signed in without an identity
set role authenticated;
select set_config('request.jwt.claims', '', false);
select t.refused($$select public.push_changes('notes', '[]')$$, '42501', 'no identity, no push');
select t.refused('select public.account_state()', '42501', 'no identity, no account');
reset role;

\echo -- pushing and pulling
select t.as_user(:A);
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000001', 'hello')) #>> '{applied,0,rev}', '1', 'a new note is number 1');
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000001', 'hello 2', 1)) #>> '{applied,0,rev}', '2', 'a change is number 2');
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000001', 'old edit', 1)) #>> '{conflicts,0,server,body}', 'hello 2', 'an outdated change is a conflict and returns the current note');
select t.is((select body from public.notes), 'hello 2', 'and changes nothing');
select t.is(public.push_changes('notes', '[{"id":"11111111-0000-4000-8000-000000000001","base_rev":2,"is_pinned":true}]') #>> '{applied,0,rev}', '3', 'an older app may send fewer columns');
select t.is((select body || is_pinned::text from public.notes), 'hello 2true', 'the others keep their value');
select t.is(public.push_changes('tags', jsonb_build_array(jsonb_build_object('id', '22222222-0000-4000-8000-000000000001', 'name', 'x', 'color', 1, 'created_at', now(), 'updated_at', now()))) #>> '{applied,0,rev}', '4', 'all tables share one counter');
select t.is(public.push_changes('notes', '[{"id":"not a uuid"},{"id":"11111111-0000-4000-8000-000000000009","title":"no dates"}]') #>> '{rejected,1,code}', '23502', 'bad rows are refused one by one');
select t.refused($$select public.push_changes('plans', '[]')$$, '22023', 'only synced tables');
select t.refused($$select public.push_changes('notes; drop table notes', '[]')$$, '22023', 'no smuggled SQL');

\echo -- someone else
select t.as_user(:B);
select t.is((select count(*) from public.notes), 0::bigint, 'B sees none of A''s notes');
update public.notes set body = 'stolen';
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000001', 'mine', 3)) #>> '{applied,0,rev}', '1', 'the same id on another account is a separate note');
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000002', 'x', 0, jsonb_build_object('user_id', :A))) #>> '{applied,0,rev}', '2', 'a forged owner is ignored');
select t.is((select count(*) from public.notes where user_id = :B), 2::bigint, 'the row belongs to B');
select t.refused(format('insert into public.notes (user_id, id, created_at, updated_at) values (%L, gen_random_uuid(), now(), now())', :A), '42501', 'nor can the owner be set directly');
select t.refused(format('update public.notes set user_id = %L', :A), '42501', 'a note cannot be given away');
select t.refused('update public.notes set server_rev = 99', '42501', 'numbers are the server''s');
select t.refused('delete from public.notes', '42501', 'no hard deletes');
select t.as_user(:A);
select t.is((select body from public.notes), 'hello 2', 'A''s note is untouched');

\echo -- deleting
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000001', 'secret text', 3, jsonb_build_object('deleted_at', now()))) #>> '{applied,0,rev}', '5', 'a deletion is a change');
select t.is((select title || body || plain_text from public.notes), '', 'and leaves no contents behind');

\echo -- reminders on notes, and what an account holds
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000004', 'x', 0, '{"remind_at":"2027-01-01T08:00"}')) #>> '{rejected}', '[]', 'a note can remind');
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000005', 'x', 0, '{"remind_at":"soon"}')) #>> '{rejected,0,code}', '23514', 'at a real time');
select t.is(public.account_contents() - 'changed_at', '{"notes": 1, "tasks": 0, "cards": 0, "others": 1}'::jsonb, 'deleted things are not counted');

\echo -- private notes
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000003', 'readable', 0, '{"lock":1}')) #>> '{rejected,0,code}', '23514', 'a locked note must be encrypted');
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000003', 'readable', 0, '{"lock":1,"cipher":"abc","vault_id":"33333333-0000-4000-8000-000000000001"}')) #>> '{rejected,0,code}', '23514', 'not next to its readable text either');
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000003', '', 0, '{"title":"","lock":1,"cipher":"abc","vault_id":"33333333-0000-4000-8000-000000000001"}')) #>> '{rejected}', '[]', 'encrypted is fine');
insert into public.vaults (id, recovery_salt, recovery) values ('33333333-0000-4000-8000-000000000001', 's', 'r');
select t.as_user(:B);
select t.is((select count(*) from public.vaults), 0::bigint, 'nobody else gets the wrapped key');

\echo -- tasks
select t.is(public.push_changes('tasks', jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 'title', 'x', 'reminder_minutes_before', -1, 'remind_at', '2027-01-01T08:00', 'when_phrase', 'بعد ٣ أيام', 'created_at', now(), 'updated_at', now()))) #>> '{rejected}', '[]', 'no reminder, own reminder and the words for the date');
select t.is(public.push_changes('tasks', jsonb_build_array(jsonb_build_object('id', gen_random_uuid(), 'title', 'x', 'remind_at', 'tomorrow', 'created_at', now(), 'updated_at', now()))) #>> '{rejected,0,code}', '23514', 'a time that is none is refused');

\echo -- nobody takes a plan
select t.refused($$insert into public.entitlements (user_id, plan, source, status, expires_at) values ('bbbbbbbb-0000-4000-8000-000000000002', 'genius', 'promo', 'active', 'infinity')$$, '42501', 'no self-made entitlement');
select t.refused($$update public.plans set media_bytes = 1e12$$, '42501', 'no raising of limits');
select t.refused($$select public.srv_apply_purchase('google_play', 't', 'bbbbbbbb-0000-4000-8000-000000000002', 'nauta_genius', 'active', true, now(), 'infinity', p_base_plan => 'monthly')$$, '42501', 'no pretended purchase');
select t.refused('select * from private.store_purchases', '42501', 'purchases cannot be listed');
select t.refused($$select private.plan_of('aaaaaaaa-0000-4000-8000-000000000001')$$, '42501', 'nor another''s plan asked for');
select t.is(public.account_state() ->> 'plan', 'basic', 'everyone starts on basic');

\echo -- the limits of the plans
select t.is((select string_agg(format('%s %s %s', id, coalesce((text_bytes / 1048576)::text, 'any'), media_bytes / 1048576), ', ' order by rank) from public.plans), 'basic 25 50, smart 125 250, genius any 1024', 'as advertised, in MB');

\echo -- space for text
reset role;
update public.plans set text_bytes = 3000 where id = 'basic';
update public.plans set text_bytes = 100000 where id = 'smart';
select t.as_user(:B);
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000010', repeat('x', 5000))) #>> '{rejected,0,code}', 'full', 'a full plan refuses more');
select t.is((select count(*) from public.notes where id = '11111111-0000-4000-8000-000000000010'), 0::bigint, 'and keeps nothing of it');
reset role; set role service_role;
select t.is(public.srv_apply_purchase('google_play', 'tok-1', :B, 'nauta_smart', 'active', true, now(), now() + interval '30 days', p_base_plan => 'monthly') ->> 'plan', 'smart', 'the store confirms a purchase');
select t.is(public.srv_apply_purchase('google_play', 'tok-1', :A, 'nauta_smart', 'active', true, now(), now() + interval '30 days', p_base_plan => 'monthly') ->> 'error', 'other_account', 'the same purchase cannot serve a second account');
select t.is(public.srv_apply_purchase('google_play', 'tok-9', null, 'nauta_smart', 'active', true, now(), now() + interval '30 days', p_base_plan => 'monthly') ->> 'error', 'unclaimed', 'a purchase of nobody is left alone');
select t.is(public.srv_apply_purchase('google_play', 'tok-8', :A, 'something', 'active', true, now(), now(), p_base_plan => 'monthly') ->> 'error', 'unknown_product', 'an unknown product gives nothing');
select t.as_user(:B);
select t.is(public.account_state() ->> 'plan', 'smart', 'B is on smart');
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000010', repeat('x', 5000))) #>> '{rejected}', '[]', 'and has room');

\echo -- upgrade, end, refund
reset role; set role service_role;
select public.srv_apply_purchase('google_play', 'tok-2', :B, 'nauta_genius', 'active', true, now(), now() + interval '30 days', 'tok-1', p_base_plan => 'monthly');
select t.as_user(:B);
select t.is(public.account_state() ->> 'plan', 'genius', 'an upgrade counts');
select t.is((select string_agg(status, ',' order by created_at, status desc) from public.entitlements), 'replaced,active', 'the first purchase is over');
reset role; set role service_role;
select public.srv_apply_purchase('google_play', 'tok-1', :B, 'nauta_smart', 'active', true, now(), now() + interval '30 days', p_base_plan => 'monthly');
reset role;
select t.is((select status from public.entitlements where plan = 'smart'), 'replaced', 'a late message about it does not bring it back');
set role service_role;
select public.srv_apply_purchase('google_play', 'tok-2', :B, 'nauta_genius', 'canceled', false, now() - interval '29 days', now() + interval '1 day', p_base_plan => 'monthly');
select t.as_user(:B);
select t.is(public.account_state() ->> 'plan', 'genius', 'cancelled: paid until the end');
reset role; set role service_role;
select public.srv_apply_purchase('google_play', 'tok-2', :B, 'nauta_genius', 'canceled', false, now() - interval '31 days', now() - interval '1 second', p_base_plan => 'monthly');
select t.as_user(:B);
select t.is(public.account_state() ->> 'plan', 'basic', 'then it is basic again, by itself');
select t.is((select length(body) from public.notes where id = '11111111-0000-4000-8000-000000000010'), 5000, 'with every note still there');
select t.is(public.push_changes('notes', t.note('11111111-0000-4000-8000-000000000010', 'short', (select server_rev::int from public.notes where id = '11111111-0000-4000-8000-000000000010'))) #>> '{rejected}', '[]', 'which can be made smaller over the limit');
reset role; set role service_role;
select public.srv_apply_purchase('google_play', 'tok-2', :B, 'nauta_genius', 'active', true, now(), now() - interval '1 hour', p_base_plan => 'monthly');
select t.as_user(:B);
select t.is(public.account_state() ->> 'plan', 'genius', 'a renewal may arrive a little late');
reset role; set role service_role;
select t.is((select count(*) from public.srv_purchases_to_check()), 0::bigint, 'just checked');
reset role; update private.store_purchases set checked_at = now() - interval '4 hours'; set role service_role;
select t.is((select token from public.srv_purchases_to_check()), 'tok-2', 'a renewal nobody reported is looked up');
select public.srv_void_purchase('tok-2');
select t.as_user(:B);
select t.is(public.account_state() ->> 'plan', 'basic', 'a refund ends it at once');
reset role; set role service_role;
select public.srv_apply_purchase('google_play', 'tok-2', :B, 'nauta_genius', 'on_hold', true, now(), now() - interval '1 hour', p_base_plan => 'monthly');
select t.as_user(:B);
select t.is(public.account_state() ->> 'plan', 'basic', 'on hold gives nothing');

\echo -- what is on sale
reset role;
update public.plans set text_bytes = 26214400 where id = 'basic';
select t.is((select string_agg(concat_ws(' ', product_id, base_plan, plan, period), ', ' order by product_id, base_plan) from private.store_products where source = 'google_play'), 'nauta_genius monthly genius month, nauta_genius yearly genius year, nauta_smart monthly smart month, nauta_smart yearly smart year', 'four things on Google Play, two plans');
set role service_role;
select t.is(public.srv_apply_purchase('google_play', 'tok-y', :A, 'nauta_smart', 'active', true, now(), now() + interval '365 days', p_base_plan => 'yearly') ->> 'period', 'year', 'paid by the year');
select t.is(public.srv_apply_purchase('google_play', 'tok-w', :A, 'nauta_genius', 'active', true, now(), now() + interval '7 days', p_base_plan => 'weekly') ->> 'error', 'unknown_product', 'a period we do not sell gives nothing');
select t.as_user(:A);
select t.is(public.account_state() ->> 'plan', 'smart', 'a yearly plan is the same plan');
select t.is(public.account_state() ->> 'media_limit', '262144000', 'with the same room');
select t.is(public.account_state() #>> '{entitlement,period}', 'year', 'and says how it is paid');
select t.refused('select * from private.store_products', '42501', 'the list is not for people');
select t.is(to_regprocedure('public.redeem_code(text, text)')::text, null, 'no code gives a plan here');

\echo -- files
reset role; delete from public.entitlements; set role service_role;
select public.srv_apply_purchase('google_play', 'tok-a', :A, 'nauta_smart', 'active', true, now(), now() + interval '30 days', p_base_plan => 'monthly');
reset role; update public.plans set media_bytes = 1000, max_file_bytes = 600 where id = 'smart';
select t.as_user(:A);
select public.push_changes('attachments', jsonb_build_array(
  jsonb_build_object('id', '44444444-0000-4000-8000-000000000001', 'file_name', 'a.jpg', 'mime_type', 'image/jpeg', 'size_bytes', 500, 'sha256', 'x', 'object_key', 'forged', 'created_at', now(), 'updated_at', now()),
  jsonb_build_object('id', '44444444-0000-4000-8000-000000000002', 'file_name', 'b.jpg', 'mime_type', 'image/jpeg', 'size_bytes', 600, 'sha256', 'x', 'created_at', now(), 'updated_at', now())));
select t.is((select count(*) from public.attachments where object_key is null), 2::bigint, 'where a file is stored cannot be claimed');
select t.refused($$update public.attachments set object_key = 'x'$$, '42501', 'nor set directly');
select t.is(public.begin_upload('44444444-0000-4000-8000-000000000001', repeat('a', 64), 601) ->> 'error', 'too_big', 'too large a file');
select t.is(public.begin_upload('44444444-0000-4000-8000-000000000009', repeat('a', 64), 500) ->> 'error', 'unknown', 'a file of no note');
select t.refused($$insert into storage.objects (bucket_id, name) values ('media', 'aaaaaaaa-0000-4000-8000-000000000001/x/y')$$, '42501', 'no upload without a reservation');
select t.is(public.begin_upload('44444444-0000-4000-8000-000000000001', repeat('a', 64), 500) ->> 'key', 'aaaaaaaa-0000-4000-8000-000000000001/44444444-0000-4000-8000-000000000001/' || repeat('a', 32), 'a place for it');
select t.is(public.begin_upload('44444444-0000-4000-8000-000000000002', repeat('b', 64), 600) ->> 'error', 'full', 'reserved space counts');
select t.is(public.finish_upload('aaaaaaaa-0000-4000-8000-000000000001/44444444-0000-4000-8000-000000000001/' || repeat('a', 32)) ->> 'error', 'missing', 'not finished before it arrived');
insert into storage.objects (bucket_id, name, metadata) values ('media', 'aaaaaaaa-0000-4000-8000-000000000001/44444444-0000-4000-8000-000000000001/' || repeat('a', 32), '{"size": 500}');
select t.as_user(:B);
select t.is((select count(*) from storage.objects), 0::bigint, 'B cannot see A''s file');
delete from storage.objects;
select t.is(public.finish_upload('aaaaaaaa-0000-4000-8000-000000000001/44444444-0000-4000-8000-000000000001/' || repeat('a', 32)) ->> 'error', 'unknown', 'nor finish it');
select t.is(public.begin_upload('44444444-0000-4000-8000-000000000001', repeat('a', 64), 5) ->> 'error', 'unknown', 'nor name it');
select t.as_user(:A);
select t.is(public.finish_upload('aaaaaaaa-0000-4000-8000-000000000001/44444444-0000-4000-8000-000000000001/' || repeat('a', 32)) ->> 'ok', 'true', 'stored');
select t.is((select object_key is not null and server_rev > 0 from public.attachments where file_name = 'a.jpg'), true, 'other devices hear about it');
select t.is((public.account_state() ->> 'media_used')::int, 500, 'its real size counts');
select t.is(public.begin_upload('44444444-0000-4000-8000-000000000001', repeat('c', 64), 400) ->> 'key' like '%' || repeat('c', 32), true, 'a new version goes next to it');
insert into storage.objects (bucket_id, name, metadata) values ('media', 'aaaaaaaa-0000-4000-8000-000000000001/44444444-0000-4000-8000-000000000001/' || repeat('c', 32), '{"size": 9999}');
select t.is(public.finish_upload('aaaaaaaa-0000-4000-8000-000000000001/44444444-0000-4000-8000-000000000001/' || repeat('c', 32)) ->> 'error', 'size', 'a larger file than announced is refused');
select t.is((public.account_state() ->> 'media_used')::int, 10499, 'and counted all the same');
select t.is(public.push_changes('attachments', jsonb_build_array(jsonb_build_object('id', '44444444-0000-4000-8000-000000000001', 'base_rev', (select server_rev from public.attachments where file_name = 'a.jpg'), 'file_name', 'renamed.jpg'))) #>> '{rejected}', '[]', 'renaming');
select t.is((select object_key is not null from public.attachments where file_name = 'renamed.jpg'), true, 'keeps the file');
reset role; set role service_role;
select public.srv_void_purchase('tok-a');
select t.as_user(:A);
select t.is((select count(*) from storage.objects), 2::bigint, 'without the plan, A''s files can still be fetched');
reset role; update public.plans set media_bytes = 400 where id = 'basic'; select t.as_user(:A);
select t.is(public.begin_upload('44444444-0000-4000-8000-000000000002', repeat('b', 64), 10) ->> 'error', 'full', 'but none added while they are more than basic has room for');

\echo -- scheduled work
reset role;
select t.is((select count(*) from cron.job), 3::bigint, 'three jobs');
select private.run_job('digests');
select t.is((select count(*) from net.calls), 0::bigint, 'nothing is called before the address is set');
select vault.create_secret('https://x.supabase.co', 'project_url');
select private.run_job('digests');
set role service_role;
select t.is(public.srv_is_scheduler('x'), false, 'a wrong secret');
reset role;
select t.is(public.srv_is_scheduler((select headers ->> 'x-jobs-secret' from net.calls)), true, 'the right one');
select t.as_user(:A);
insert into public.profiles (timezone, email_daily, daily_minute, locale) values ('Africa/Cairo', true, 0, 'ar');
select t.refused($$update public.profiles set timezone = 'Mars/Base'$$, '22023', 'a time zone that exists');
select t.refused($$update public.profiles set last_digest_on = null$$, '42501', 'the last email is the server''s to note');
select public.push_changes('tasks', jsonb_build_array(
  jsonb_build_object('id', gen_random_uuid(), 'title', 'late', 'due_date', '2020-01-01', 'created_at', now(), 'updated_at', now()),
  jsonb_build_object('id', gen_random_uuid(), 'title', 'far', 'due_date', '2999-01-01', 'created_at', now(), 'updated_at', now())));
reset role; set role service_role;
select t.is((select jsonb_array_length(tasks) from public.srv_digests_due()), 1, 'one task for the email');
select public.srv_digest_sent(:A, (select today from public.srv_digests_due()));
select t.is((select count(*) from public.srv_digests_due()), 0::bigint, 'and only one email a day');
reset role;
update storage.objects set created_at = now() - interval '3 days';
select t.is((select count(*) from public.srv_orphan_media()), 0::bigint, 'reserved and used files are not orphans');
delete from private.uploads;
select t.is((select count(*) from public.srv_orphan_media()), 1::bigint, 'the refused one is');

\echo -- leaving
delete from auth.users where id = :A;
select t.is((select count(*) from public.notes where user_id = :A) + (select count(*) from public.vaults) + (select count(*) from private.accounts where user_id = :A) + (select count(*) from private.store_purchases where user_id = :A), 0::bigint, 'deleting an account takes everything with it');

\echo -- nothing left open
select t.is((select string_agg(c.relname, ', ') from pg_class c where c.relnamespace in ('public'::regnamespace, 'private'::regnamespace) and c.relkind = 'r' and not c.relrowsecurity), null, 'row level security is on everywhere');
select t.is((select string_agg(p.oid::regprocedure::text, ', ') from pg_proc p where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace) and has_function_privilege('anon', p.oid, 'execute')), null, 'strangers can run nothing');
select t.is((select string_agg(p.proname, ', ' order by p.proname) from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute')), 'account_contents, account_state, begin_upload, finish_upload, push_changes', 'people can run exactly these');
select t.is((select string_agg(p.proname, ', ') from pg_proc p where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace) and not exists (select 1 from unnest(p.proconfig) s where s like 'search_path=%')), null, 'every function has a fixed search path');
update public.plans set text_bytes = 26214400 where id = 'basic';
\o
\echo -- all access tests passed
