#!/bin/sh
# A throwaway Postgres with the migrations applied.
#   server.sh start   prints the folder it lives in (also its socket folder)
#   server.sh stop <folder>
set -eu
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
if [ "$1" = stop ]; then
  case "$2" in /tmp/noteit-pg.*) ;; *) echo "not one of ours: $2" >&2; exit 1 ;; esac
  pg_ctl -D "$2/data" -m immediate stop >/dev/null 2>&1 || true
  rm -rf "$2"
  exit 0
fi
dir=$(mktemp -d /tmp/noteit-pg.XXXXXX) # short: socket paths have a limit
fail() { cat "$dir/out" >&2; sh "$0" stop "$dir"; exit 1; }
initdb -D "$dir/data" -U postgres -A trust --locale=C --encoding=UTF8 >"$dir/out" 2>&1 || fail
pg_ctl -D "$dir/data" -w -o "-k $dir -c listen_addresses='' -c fsync=off" -l "$dir/log" start >"$dir/out" 2>&1 || fail
run() { psql -X -q -v ON_ERROR_STOP=1 -h "$dir" -U postgres -d postgres "$@" >"$dir/out" 2>&1; }
run -f "$here/supabase_stub.sql" || fail
for m in "$here"/../migrations/*.sql; do
  # These two extensions only exist on Supabase; the stub stands in for them.
  sed -E '/^create extension if not exists pg_(cron|net)/d' "$m" | run --single-transaction -f - || { echo "FAILED: $m" >&2; fail; }
done
echo "$dir"
