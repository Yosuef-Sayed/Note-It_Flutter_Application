#!/bin/sh
# Runs the migrations and the tests on a throwaway Postgres (needs only the
# Postgres programs; no Docker, no Supabase project).
set -eu
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
dir=$(mktemp -d)
trap 'pg_ctl -D "$dir/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$dir"' EXIT
initdb -D "$dir/data" -U postgres -A trust --locale=C --encoding=UTF8 >/dev/null
pg_ctl -D "$dir/data" -w -o "-k $dir -c listen_addresses='' -c fsync=off" -l "$dir/log" start >/dev/null
run() { psql -X -q -v ON_ERROR_STOP=1 -h "$dir" -U postgres -d postgres "$@"; }
run -f "$here/supabase_stub.sql"
for m in "$here"/../migrations/*.sql; do
  # These two extensions only exist on Supabase; the stub stands in for them.
  sed -E '/^create extension if not exists pg_(cron|net)/d' "$m" | run --single-transaction -o /dev/null -f - || { echo "FAILED: $m"; exit 1; }
done
run -f "$here/access_test.sql"
sh "$here/race_test.sh" "$dir"
