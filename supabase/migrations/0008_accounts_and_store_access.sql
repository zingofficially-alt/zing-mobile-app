-- Account and store-access fixes.
--
-- 1. A user could delete their own profile row and insert a new one with
--    role 'Admin' (the role guard ran on UPDATE only). Profiles are now made
--    only by the sign-up trigger (or an admin), only an admin can delete one,
--    and a guard resets role / store access on any insert by a non-admin.
-- 2. The "Restaurant Owner" choice at sign-up was lost. It is now saved as
--    profiles.owner_requested, and an admin approves or declines it with
--    review_owner_request(), which sets role 'Owner' and tells the user.
-- 3. Uploads use upsert, which the storage API checks against SELECT as well
--    as INSERT/UPDATE policies. The public buckets had no SELECT policy.
-- 4. Switching an owner's store access off used to mark their latest payment
--    Completed (which re-activated their stores, permanently). Store access
--    now changes only through set_store_access(): approving records a new
--    payment at the app-wide registration fee, revoking hides the stores.

-- ---------------------------------------------------------------- 1. profiles
drop policy if exists profiles_insert on public.profiles;
drop policy if exists profiles_delete on public.profiles;
create policy profiles_delete on public.profiles for delete to authenticated
  using (public.is_admin());

create or replace function public.guard_profile_insert() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not public.is_admin() then
    new.role := 'User';
    new.store_access := false;
    new.has_paid := false;
  end if;
  return new;
end $$;

drop trigger if exists guard_profile_insert on public.profiles;
create trigger guard_profile_insert before insert on public.profiles
  for each row execute function public.guard_profile_insert();

-- ---------------------------------------------------------------- 2. owner requests
alter table public.profiles
  add column if not exists owner_requested boolean not null default false;

-- Sign-up metadata may carry {"owner_request": true}.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles(id, email, phone_number, name, owner_requested)
  values (new.id, coalesce(new.email,''),
          coalesce(nullif(new.phone,''), new.raw_user_meta_data->>'phone_number', ''),
          coalesce(new.raw_user_meta_data->>'name',''),
          coalesce(new.raw_user_meta_data->>'owner_request', '') = 'true')
  on conflict do nothing;
  return new;
end $$;

create or replace function public.review_owner_request(p_user_id uuid, p_approve boolean)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then
    raise exception 'Only an admin can review owner requests.' using errcode = '42501';
  end if;

  update public.profiles
     set role = case when p_approve and role = 'User' then 'Owner' else role end,
         owner_requested = false
   where id = p_user_id;
  if not found then
    raise exception 'User not found.';
  end if;

  insert into public.notifications(user_id, title, body, type)
  values (p_user_id,
          case when p_approve then 'You are now a store owner' else 'Store owner request' end,
          case when p_approve
               then 'Your store owner account is approved. Pay the registration fee to open your store.'
               else 'Your request to become a store owner was not approved. Contact support for details.' end,
          'system');
end $$;
revoke all on function public.review_owner_request(uuid, boolean) from public, anon;
grant execute on function public.review_owner_request(uuid, boolean) to authenticated;

-- ---------------------------------------------------------------- 3. storage
-- Public buckets are readable by URL anyway; this lets upsert see the object.
drop policy if exists "read public bucket objects" on storage.objects;
create policy "read public bucket objects" on storage.objects
  for select to authenticated
  using (bucket_id in ('store-images', 'product-images', 'profile-images', 'banners'));

-- ---------------------------------------------------------------- 4. store access
create or replace function public.set_store_access(p_user_id uuid, p_access boolean)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then
    raise exception 'Only an admin can change store access.' using errcode = '42501';
  end if;
  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'User not found.';
  end if;

  if p_access then
    -- A new Completed payment starts a fresh 30 days and (through the
    -- payment_reactivate trigger) shows the owner's stores again.
    insert into public.payments(user_id, store_id, amount, currency, items, payment_status)
    select p_user_id,
           (select s.id from public.stores s where s.owner_id = p_user_id order by s.created_at limit 1),
           coalesce(a.registration_amount, 0), coalesce(a.currency, 'INR'),
           'Store subscription (approved by admin)', 'Completed'
    from (select 1) one
    left join public.app_settings a on a.id = 'default';
    update public.profiles set store_access = true, has_paid = true where id = p_user_id;
  else
    update public.profiles set store_access = false, has_paid = false where id = p_user_id;
    update public.stores set is_active = false where owner_id = p_user_id and is_active;
  end if;
end $$;
revoke all on function public.set_store_access(uuid, boolean) from public, anon;
grant execute on function public.set_store_access(uuid, boolean) to authenticated;
