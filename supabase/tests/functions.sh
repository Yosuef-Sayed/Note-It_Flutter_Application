#!/bin/sh
# Type-checks the Edge Functions and tests them against a throwaway Postgres.
# Needs node; Deno itself is fetched by npx into its cache.
set -eu
cd "$(dirname "$0")/../.."
deno=${DENO:-"npx --yes deno@2.9.10"}
for f in supabase/functions/*/index.ts; do $deno check --no-config --no-lock "$f"; done
$deno test -A --no-lock --no-check supabase/tests/functions_test.ts
