#!/bin/sh
# Runs the migrations and the tests on a throwaway Postgres (needs only the
# Postgres programs; no Docker, no Supabase project).
set -eu
export LC_ALL=C
here=$(cd "$(dirname "$0")" && pwd)
dir=$(sh "$here/server.sh" start)
trap 'sh "$here/server.sh" stop "$dir"' EXIT
psql -X -q -v ON_ERROR_STOP=1 -h "$dir" -U postgres -d postgres -f "$here/access_test.sql"
sh "$here/race_test.sh" "$dir"
