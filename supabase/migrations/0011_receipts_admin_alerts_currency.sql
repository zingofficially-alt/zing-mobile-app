-- v2 app backend fixes.
--
-- 1. Currency: the app shows Sri Lankan rupees (Rs), so the default is LKR.
-- 2. payment_receipts: a store owner uploads the bank transfer receipt for
--    the access fee from the app; an admin approves it (which records the
--    payment and turns store access on) or rejects it with a reason.
-- 3. Admin notifications: every admin gets a notification row for a new
--    owner request, a new store, a receipt to check, and a daily summary.
--    Owners are warned 3 days before access ends and told when it ended.
-- 4. Daily job: expire_store_access() and the reminders run every day at
--    01:00 UTC with pg_cron. Where pg_cron is missing, the Node API calls
--    run_daily_jobs() once a day instead (server/src/daily.js).

-- ---------------------------------------------------------------- 1. currency
alter table public.app_settings alter column currency set default 'LKR';
update public.app_settings set currency = 'LKR' where currency = 'INR';

-- ---------------------------------------------------------------- helpers
-- Notifies one user (any type, unlike notify() which is for orders).
create or replace function public.notify_user(uid uuid, t text, b text, kind text, d jsonb default null)
returns void language sql security definer set search_path = public as $$
  insert into public.notifications(user_id, title, body, type, data)
  select uid, t, b, kind, d where uid is not null;
$$;
revoke all on function public.notify_user(uuid, text, text, text, jsonb) from public, anon, authenticated;

-- Notifies every admin.
create or replace function public.notify_admins(t text, b text, kind text, d jsonb default null)
returns int language plpgsql security definer set search_path = public as $$
declare
  n int;
begin
  insert into public.notifications(user_id, title, body, type, data)
  select p.id, t, b, kind, d from public.profiles p where p.role = 'Admin';
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function public.notify_admins(text, text, text, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------- 2. receipts
create table if not exists public.payment_receipts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  store_id uuid references public.stores(id) on delete set null,
  amount numeric(12,2) not null check (amount > 0 and amount <= 1000000),
  -- Path in the private payment-receipts bucket: '<user id>/<file>.jpg'.
  image_path text not null check (length(image_path) between 3 and 300),
  note text not null default '' check (length(note) <= 500),
  status text not null default 'Pending' check (status in ('Pending', 'Approved', 'Rejected')),
  reject_reason text check (length(reject_reason) <= 500),
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists payment_receipts_status_idx on public.payment_receipts(status, created_at desc);
create index if not exists payment_receipts_user_idx on public.payment_receipts(user_id, created_at desc);
-- One receipt waiting at a time per owner.
create unique index if not exists payment_receipts_one_pending
  on public.payment_receipts(user_id) where status = 'Pending';

alter table public.payment_receipts enable row level security;
drop policy if exists receipts_read on public.payment_receipts;
create policy receipts_read on public.payment_receipts for select to authenticated
  using (user_id = auth.uid() or public.is_admin());
drop policy if exists receipts_insert on public.payment_receipts;
create policy receipts_insert on public.payment_receipts for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'Owner')
    and (store_id is null or public.is_store_owner(store_id))
    and split_part(image_path, '/', 1) = auth.uid()::text
  );
-- No update/delete policies: admins review through review_payment_receipt().

-- A new receipt always starts Pending and unreviewed, whatever the client sent.
create or replace function public.guard_receipt_insert() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and not public.is_admin() then
    new.status := 'Pending';
    new.reject_reason := null;
    new.reviewed_by := null;
    new.reviewed_at := null;
    new.created_at := now();
  end if;
  return new;
end $$;
drop trigger if exists guard_receipt on public.payment_receipts;
create trigger guard_receipt before insert on public.payment_receipts
  for each row execute function public.guard_receipt_insert();

create or replace function public.receipt_alerts_admins() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  who text;
begin
  select coalesce(nullif(name, ''), email) into who from public.profiles where id = new.user_id;
  perform public.notify_admins(
    'Payment receipt to check',
    coalesce(who, 'A store owner') || ' sent a receipt for Rs ' || to_char(new.amount, 'FM999,999,990') || '.',
    'payment',
    jsonb_build_object('receipt_id', new.id, 'user_id', new.user_id));
  return new;
end $$;
drop trigger if exists receipt_alert on public.payment_receipts;
create trigger receipt_alert after insert on public.payment_receipts
  for each row execute function public.receipt_alerts_admins();

-- Admin approves (records a Completed payment = 30 more days, shows the
-- stores) or rejects (with a reason the owner sees).
create or replace function public.review_payment_receipt(p_id uuid, p_approve boolean, p_reason text default null)
returns void
language plpgsql security definer set search_path = public as $$
declare
  r public.payment_receipts;
  cur text;
begin
  if not public.is_admin() then
    raise exception 'Only an admin can review receipts.' using errcode = '42501';
  end if;
  select * into r from public.payment_receipts where id = p_id for update;
  if not found then
    raise exception 'Receipt not found.';
  end if;
  if r.status <> 'Pending' then
    raise exception 'This receipt was already %.', lower(r.status);
  end if;

  if p_approve then
    select coalesce(currency, 'LKR') into cur from public.app_settings where id = 'default';
    insert into public.payments(user_id, store_id, amount, currency, items, payment_status)
    values (r.user_id,
            coalesce(r.store_id, (select s.id from public.stores s where s.owner_id = r.user_id order by s.created_at limit 1)),
            r.amount, coalesce(cur, 'LKR'), 'Store subscription (receipt approved)', 'Completed');
    update public.profiles set store_access = true, has_paid = true where id = r.user_id;
    update public.payment_receipts
       set status = 'Approved', reviewed_by = auth.uid(), reviewed_at = now()
     where id = p_id;
    perform public.notify_user(r.user_id, 'Payment approved',
      'Your payment was checked. Your store is live for the next 30 days.', 'payment',
      jsonb_build_object('receipt_id', p_id));
  else
    update public.payment_receipts
       set status = 'Rejected', reject_reason = nullif(trim(coalesce(p_reason, '')), ''),
           reviewed_by = auth.uid(), reviewed_at = now()
     where id = p_id;
    perform public.notify_user(r.user_id, 'Payment receipt not accepted',
      coalesce(nullif(trim(coalesce(p_reason, '')), ''), 'We could not match this receipt to a payment.')
        || ' Please send a new receipt or contact support.', 'payment',
      jsonb_build_object('receipt_id', p_id));
  end if;
end $$;
revoke all on function public.review_payment_receipt(uuid, boolean, text) from public, anon;
grant execute on function public.review_payment_receipt(uuid, boolean, text) to authenticated;

-- Private bucket for receipts: owners upload into their own folder; only the
-- owner and admins can read.
insert into storage.buckets (id, name, public) values ('payment-receipts', 'payment-receipts', false)
on conflict (id) do nothing;

drop policy if exists "owners upload their receipts" on storage.objects;
create policy "owners upload their receipts" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'payment-receipts' and split_part(name, '/', 1) = auth.uid()::text);

drop policy if exists "owners and admins read receipts" on storage.objects;
create policy "owners and admins read receipts" on storage.objects
  for select to authenticated
  using (bucket_id = 'payment-receipts'
         and (split_part(name, '/', 1) = auth.uid()::text or public.is_admin()));

-- ---------------------------------------------------------------- 3. admin alerts
create or replace function public.owner_request_alerts_admins() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.owner_requested and new.role = 'User'
     and (tg_op = 'INSERT' or not coalesce(old.owner_requested, false)) then
    perform public.notify_admins(
      'New store owner request',
      coalesce(nullif(new.name, ''), new.email, 'Someone') || ' asked to become a store owner.',
      'system',
      jsonb_build_object('user_id', new.id));
  end if;
  return new;
end $$;
drop trigger if exists owner_request_alert on public.profiles;
create trigger owner_request_alert after insert or update of owner_requested on public.profiles
  for each row execute function public.owner_request_alerts_admins();

create or replace function public.new_store_alerts_admins() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  has_access boolean;
begin
  select store_access into has_access from public.profiles where id = new.owner_id;
  perform public.notify_admins(
    'New store registered',
    new.name || case when coalesce(has_access, false) then ' is live.' else ' is waiting for access.' end,
    'system',
    jsonb_build_object('store_id', new.id, 'user_id', new.owner_id));
  return new;
end $$;
drop trigger if exists new_store_alert on public.stores;
create trigger new_store_alert after insert on public.stores
  for each row execute function public.new_store_alerts_admins();

-- ---------------------------------------------------------------- 4. daily jobs
-- One row per day the jobs ran, so pg_cron and the Node API never both run them.
create table if not exists private.daily_job_runs (
  day date primary key,
  ran_at timestamptz not null default now(),
  report jsonb
);
-- Owners whose access ends within 3 days get one reminder a day; owners whose
-- access just ended are told; admins get one summary. Returns a short report.
create or replace function public.run_daily_jobs()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  warned int := 0;
  lapsed_owners uuid[];
  hidden int;
  joined int;
  waiting int;
  receipts int;
  v_report jsonb;
begin
  insert into private.daily_job_runs(day) values ((now() at time zone 'utc')::date)
  on conflict (day) do nothing;
  if not found then
    return jsonb_build_object('skipped', true, 'reason', 'already ran today');
  end if;

  -- Reminders: latest payment between 27 and 30 days ago.
  with due as (
    select p.id, max(pay.paid_at) as last_paid
    from public.profiles p join public.payments pay on pay.user_id = p.id
    where p.role = 'Owner' and p.store_access and pay.payment_status = 'Completed'
    group by p.id
    having max(pay.paid_at) between now() - interval '30 days' and now() - interval '27 days'
  ), sent as (
    insert into public.notifications(user_id, title, body, type, data)
    select due.id, 'Store access ends soon',
           'Your store access ends on ' || to_char(due.last_paid + interval '30 days', 'DD Mon')
             || '. Renew now so customers can still find you.',
           'payment', jsonb_build_object('kind', 'access_reminder')
    from due
    returning 1
  )
  select count(*) into warned from sent;

  -- Who is about to lapse (to tell them after the expiry runs).
  select coalesce(array_agg(p.id), '{}') into lapsed_owners
  from public.profiles p
  where p.role = 'Owner' and p.store_access
    and coalesce((select max(pay.paid_at) from public.payments pay where pay.user_id = p.id),
                 'epoch'::timestamptz) < now() - interval '30 days';

  hidden := public.expire_store_access();

  insert into public.notifications(user_id, title, body, type, data)
  select u, 'Store access ended',
         'Your store is hidden from customers. Pay the access fee and send the receipt from the app to show it again.',
         'payment', jsonb_build_object('kind', 'access_ended')
  from unnest(lapsed_owners) u;

  select count(*) into joined from public.profiles where created_at > now() - interval '1 day';
  select count(*) into waiting from public.profiles where owner_requested and role = 'User';
  select count(*) into receipts from public.payment_receipts where status = 'Pending';

  if joined + waiting + receipts + coalesce(array_length(lapsed_owners, 1), 0) > 0 then
    perform public.notify_admins(
      'Daily summary',
      joined || ' new account' || case when joined = 1 then '' else 's' end || ' today, '
        || waiting || ' owner request' || case when waiting = 1 then '' else 's' end || ' waiting, '
        || receipts || ' receipt' || case when receipts = 1 then '' else 's' end || ' to check, '
        || coalesce(array_length(lapsed_owners, 1), 0) || ' store access expired.',
      'system',
      jsonb_build_object('kind', 'daily_summary'));
  end if;

  v_report := jsonb_build_object('reminders', warned, 'expired_owners', coalesce(array_length(lapsed_owners, 1), 0),
                               'stores_hidden', hidden, 'new_accounts', joined,
                               'owner_requests', waiting, 'receipts_pending', receipts);
  update private.daily_job_runs set report = v_report
   where day = (now() at time zone 'utc')::date;
  return v_report;
end $$;
revoke all on function public.run_daily_jobs() from public, anon, authenticated;
-- The Node API (service-role key) runs it once a day where pg_cron is missing.
do $$ begin
  grant execute on function public.run_daily_jobs() to service_role;
exception when undefined_object then null; end $$;

-- Replace the 0005 schedule (expiry only) with the full daily run.
do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.unschedule(jobid) from cron.job where jobname = 'expire-store-access';
    perform cron.schedule('zing-daily-jobs', '0 1 * * *', 'select public.run_daily_jobs()');
  end if;
end $$;
