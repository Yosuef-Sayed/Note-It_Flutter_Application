#!/bin/sh
# Two devices of one account at the same moment.
set -eu
q() { psql -X -q -A -t -v ON_ERROR_STOP=1 -h "$1" -U postgres -d postgres; }
d=$1
B=bbbbbbbb-0000-4000-8000-000000000002
who="set role authenticated; set request.jwt.claims = '{\"sub\":\"$B\"}';"
row() { echo "[{\"id\":\"$1\",\"base_rev\":$2,\"title\":\"$3\",\"created_at\":\"2027-01-01T00:00Z\",\"updated_at\":\"2027-01-01T00:00Z\"}]"; }
N=77777777-0000-4000-8000-000000000001
rev=$(echo "$who select public.push_changes('notes', '$(row $N 0 start)') #>> '{applied,0,rev}';" | q "$d")
# The first device takes its time to commit; the second reads and writes meanwhile.
echo "$who begin; select public.push_changes('notes', '$(row $N "$rev" first)'); select pg_sleep(1); commit;" | q "$d" >"$d/one" &
sleep 0.4
start=$(date +%s)
echo "$who select public.push_changes('notes', '$(row $N "$rev" second)');" | q "$d" >"$d/two"
wait
grep -q '"applied": \[{' "$d/one" || { echo "FAILED: the first change"; cat "$d/one"; exit 1; }
grep -q '"title": "first"' "$d/two" || { echo "FAILED: the second must be told about the first"; cat "$d/two"; exit 1; }
echo "ok  two changes to one note: one wins, the other is a conflict"

O=77777777-0000-4000-8000-000000000002; P=77777777-0000-4000-8000-000000000003
echo "$who begin; select public.push_changes('notes', '$(row $O 0 slow)'); select pg_sleep(1); commit;" | q "$d" >/dev/null &
sleep 0.4
echo "$who select public.push_changes('notes', '$(row $P 0 fast)');" | q "$d" >"$d/fast"
grep -q '"applied": \[{' "$d/fast" || { echo "FAILED: the quick change"; cat "$d/fast"; exit 1; }
# By the time the later number is visible, the earlier one is too.
seen=$(echo "$who select count(*) from public.notes where id in ('$O', '$P');" | q "$d")
wait
[ "$seen" = 2 ] || { echo "FAILED: a change could be skipped ($seen)"; exit 1; }
echo "ok  a device can't skip a change that is still being written"

# The app and Google's message about one purchase arrive together, often.
echo "insert into auth.users (id, email, email_confirmed_at) values ('cccccccc-0000-4000-8000-000000000001', 'c@x', now());" | q "$d"
for n in 1 2 3 4 5 6 7 8; do
  echo "set role service_role; select public.srv_apply_purchase('google_play', 'same', 'cccccccc-0000-4000-8000-000000000001', 'nauta_smart', 'active', true, now(), now() + interval '1 year', p_base_plan => 'yearly') ->> 'ok';" | q "$d" >"$d/r$n" &
done
wait
[ "$(cat "$d"/r? | grep -c true)" = 8 ] || { echo "FAILED: a report of a purchase got lost"; exit 1; }
[ "$(echo "select count(*) from public.entitlements where user_id = 'cccccccc-0000-4000-8000-000000000001';" | q "$d")" = 1 ] || { echo "FAILED: one purchase counted twice"; exit 1; }
echo "ok  eight reports of one purchase: it counts once"
