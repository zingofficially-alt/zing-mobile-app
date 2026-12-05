-- Second batch of audit fixes.
--
-- 1. Orders and payments outlive the store or account they belong to.
--    Deleting a store or an account used to delete every order with it
--    (including the other side's history). Now the link is set to null and
--    the order keeps the store's name.
-- 2. Owners can no longer set their own stores.registration_amount; the fee
--    comes from app_settings only.
-- 3. An owner whose store access has lapsed can no longer add or change
--    products or videos (the app already hides those screens).
-- 4. Value checks on prices, stock, discounts and statuses.
-- 5. Indexes for the lookups the app makes, and updated_at columns.
-- 6. recommend_products() skips hidden stores.
-- 7. Chat: only admins (and the trigger) change a chat's preview row;
--    "last seen" is recorded and readable by the other chat member.
-- 8. Upload limits on the buckets (size and image types).

-- ---------------------------------------------------------------- 1. history
alter table public.orders alter column store_id drop not null;
alter table public.orders alter column user_id drop not null;
alter table public.orders drop constraint if exists orders_store_id_fkey;
alter table public.orders add constraint orders_store_id_fkey
  foreign key (store_id) references public.stores(id) on delete set null;
alter table public.orders drop constraint if exists orders_user_id_fkey;
alter table public.orders add constraint orders_user_id_fkey
  foreign key (user_id) references public.profiles(id) on delete set null;

alter table public.payments alter column user_id drop not null;
alter table public.payments drop constraint if exists payments_user_id_fkey;
alter table public.payments add constraint payments_user_id_fkey
  foreign key (user_id) references public.profiles(id) on delete set null;

-- The store's name at the time of the order, for history after a delete.
alter table public.orders add column if not exists store_name text;
update public.orders o set store_name = s.name
  from public.stores s where s.id = o.store_id and o.store_name is null;

create or replace function public.order_store_name() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.store_name is null and new.store_id is not null then
    select name into new.store_name from public.stores where id = new.store_id;
  end if;
  return new;
end $$;
drop trigger if exists order_store_name on public.orders;
create trigger order_store_name before insert on public.orders
  for each row execute function public.order_store_name();

-- The "set null" on delete is an update of orders, which guard_order_update
-- would refuse (the store or account is gone). Let it through when it comes
-- from the foreign key (a nested trigger) and only clears those links.
create or replace function public.guard_order_update() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  requested text := new.status;
  flow text[] := array['Pending','Processed','Shipped','Delivered'];
  i int;
begin
  if pg_trigger_depth() > 1
     and new.status is not distinct from old.status
     and (new.store_id is null or new.store_id = old.store_id)
     and (new.user_id is null or new.user_id = old.user_id)
     and (row(new.total_price, new.delivery_fee, new.stock_reserved, new.cancelled_by)
          is not distinct from row(old.total_price, old.delivery_fee, old.stock_reserved, old.cancelled_by)) then
    return new;
  end if;

  if auth.uid() is null or public.is_admin() then
    -- Service role, SQL editor or an admin: no step rules.
    if requested = 'Cancelled' and old.status <> 'Cancelled' and new.cancelled_by is null then
      new.cancelled_by := 'admin';
    end if;

  elsif public.is_store_owner(old.store_id) then
    new.user_id := old.user_id;
    new.store_id := old.store_id;
    new.total_price := old.total_price;
    new.delivery_fee := old.delivery_fee;
    new.stock_reserved := old.stock_reserved;
    new.cancelled_by := old.cancelled_by;
    new.store_name := old.store_name;
    if requested is distinct from old.status then
      if old.status in ('Delivered','Cancelled') then
        raise exception 'This order is already %.', lower(old.status);
      end if;
      if requested = 'Cancelled' then
        new.cancelled_by := 'store';
      else
        i := array_position(flow, old.status);
        if i is null or flow[i + 1] is distinct from requested then
          raise exception 'Move the order to the next step only.';
        end if;
      end if;
    end if;

  elsif old.user_id = auth.uid() then
    if requested is distinct from old.status
       and not (old.status = 'Pending' and requested = 'Cancelled') then
      raise exception 'You can cancel an order only before the store starts on it.';
    end if;
    new := old;           -- the customer can change nothing else
    new.status := requested;
    if requested = 'Cancelled' and old.status <> 'Cancelled' then
      new.cancelled_by := 'customer';
    end if;

  else
    raise exception 'Not allowed.' using errcode = '42501';
  end if;

  -- Cancelling puts the reserved stock back, once.
  if new.status = 'Cancelled' and old.status <> 'Cancelled' and old.stock_reserved then
    update public.products p set quantity = p.quantity + oi.quantity
      from public.order_items oi
     where oi.order_id = old.id and oi.product_id = p.id;
    new.stock_reserved := false;
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------- 2. registration fee
create or replace function public.guard_store_write() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not public.is_admin() then
    if tg_op = 'INSERT' then
      new.is_active := true;
      new.registration_amount := null;
    else
      new.is_active := old.is_active;
      new.registration_amount := old.registration_amount;
    end if;
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------- 3. lapsed owners
create or replace function public.can_manage_store(sid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.stores s join public.profiles p on p.id = s.owner_id
                 where s.id = sid and s.owner_id = auth.uid() and p.store_access);
$$;

drop policy if exists products_write on public.products;
create policy products_write on public.products for all to authenticated
  using (public.can_manage_store(store_id) or public.is_admin())
  with check (public.can_manage_store(store_id) or public.is_admin());

drop policy if exists videos_write on public.store_videos;
create policy videos_write on public.store_videos for all to authenticated
  using (public.can_manage_store(store_id) or public.is_admin())
  with check (public.can_manage_store(store_id) or public.is_admin());

-- ---------------------------------------------------------------- 4. value checks
-- Bring existing rows inside the limits first.
update public.products set price = 0 where price < 0;
update public.products set quantity = 0 where quantity < 0;
update public.products set discount = least(greatest(discount, 0), 100)
 where discount is not null and (discount < 0 or discount > 100);
update public.stores set delivery_cost = 0 where delivery_cost < 0;
update public.orders set status = 'Pending'
 where status not in ('Pending','Processed','Shipped','Delivered','Cancelled');
update public.payments set payment_status = 'Pending'
 where payment_status not in ('Pending','Completed','Failed','Refunded');

do $$ begin
  alter table public.products add constraint products_price_check check (price >= 0);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.products add constraint products_quantity_check check (quantity >= 0);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.products add constraint products_discount_check check (discount between 0 and 100);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.stores add constraint stores_delivery_cost_check check (delivery_cost >= 0);
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.orders add constraint orders_status_check
    check (status in ('Pending','Processed','Shipped','Delivered','Cancelled'));
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.payments add constraint payments_status_check
    check (payment_status in ('Pending','Completed','Failed','Refunded'));
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.payments add constraint payments_amount_check check (amount >= 0);
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------- 5. indexes, updated_at
create index if not exists user_favorites_store_idx on public.user_favorites(store_id);
create index if not exists chats_store_updated_idx on public.chats(store_id, last_updated desc);
create index if not exists payments_user_paid_idx on public.payments(user_id, paid_at desc);
create index if not exists payments_store_idx on public.payments(store_id);
create index if not exists user_events_user_created_idx on public.user_events(user_id, created_at);
create index if not exists user_events_product_idx on public.user_events(product_id);
create index if not exists order_items_product_idx on public.order_items(product_id);
create index if not exists store_ratings_user_idx on public.store_ratings(user_id);
create index if not exists chat_messages_sender_idx on public.chat_messages(sender_id);
create index if not exists notifications_unread_idx on public.notifications(user_id) where not is_read;

create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

do $$
declare t text;
begin
  foreach t in array array['profiles','stores','products','orders'] loop
    execute format('alter table public.%I add column if not exists updated_at timestamptz not null default now()', t);
    execute format('drop trigger if exists touch_updated_at on public.%I', t);
    execute format('create trigger touch_updated_at before update on public.%I
                    for each row execute function public.touch_updated_at()', t);
  end loop;
end $$;

-- ---------------------------------------------------------------- 6. recommendations
create or replace function public.recommend_products(uid uuid, lim int default 10)
returns setof public.products
language sql stable security definer set search_path = public as $$
  with interest as (
    select distinct s.category
    from public.user_events e
    join public.stores s on s.id = e.store_id
    where e.user_id = uid and e.created_at > now() - interval '30 days'
  ),
  popularity as (
    select product_id, count(*) as n from public.user_events
    where product_id is not null and created_at > now() - interval '90 days'
    group by product_id
  )
  select p.*
  from public.products p
  join public.stores s on s.id = p.store_id
  left join popularity pop on pop.product_id = p.id
  where p.is_available and p.quantity > 0 and s.is_active
  order by (s.category in (select category from interest)) desc,
           coalesce(pop.n, 0) desc, p.created_at desc
  limit lim;
$$;
revoke all on function public.recommend_products(uuid, int) from public, anon, authenticated;

-- ---------------------------------------------------------------- 7. chat
drop policy if exists chats_update on public.chats;
create policy chats_update on public.chats for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- The signed-in user is active now (called by the app, at most once a minute).
create or replace function public.touch_last_active() returns void
language sql security definer set search_path = public as $$
  update public.profiles set last_active_at = now() where id = auth.uid();
$$;
revoke all on function public.touch_last_active() from public, anon;
grant execute on function public.touch_last_active() to authenticated;

-- When the other member of a chat was last active (null if not a member).
create or replace function public.chat_partner_last_seen(p_chat_id uuid) returns timestamptz
language sql stable security definer set search_path = public as $$
  select case when c.user_id = auth.uid() then owner_p.last_active_at
              when s.owner_id = auth.uid() then customer_p.last_active_at end
  from public.chats c
  join public.stores s on s.id = c.store_id
  left join public.profiles owner_p on owner_p.id = s.owner_id
  left join public.profiles customer_p on customer_p.id = c.user_id
  where c.id = p_chat_id;
$$;
revoke all on function public.chat_partner_last_seen(uuid) from public, anon;
grant execute on function public.chat_partner_last_seen(uuid) to authenticated;

-- ---------------------------------------------------------------- 8. upload limits
do $$
begin
  if exists (select 1 from information_schema.columns
             where table_schema = 'storage' and table_name = 'buckets'
               and column_name = 'allowed_mime_types') then
    update storage.buckets
       set file_size_limit = 10 * 1024 * 1024,
           allowed_mime_types = array['image/jpeg','image/png','image/webp','image/heic','image/gif']
     where id in ('store-images','product-images','profile-images','chat-images','banners');
  end if;
end $$;
