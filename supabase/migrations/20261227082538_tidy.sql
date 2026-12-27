-- Note It! backend, part 5: two remarks of Supabase's own checks.

-- Lets the database find the redemptions of a deleted account's plans.
create index promo_redemptions_entitlement_idx on private.promo_redemptions (entitlement_id);

-- Supabase's helper that turns on row level security for new tables runs by
-- itself; nobody needs to be able to call it.
do $$
begin
  if to_regprocedure('public.rls_auto_enable()') is not null then
    revoke all on function public.rls_auto_enable() from public, anon, authenticated;
  end if;
end $$;
