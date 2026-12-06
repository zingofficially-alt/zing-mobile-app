-- Phone push notifications (Firebase Cloud Messaging).
--
-- * device_tokens: one row per phone that has push turned on. The app adds
--   and removes its own token through register_device / unregister_device.
-- * Every new notification row, and every new chat message, is sent to the
--   Node API (POST /internal/push) with pg_net. The API looks up the user's
--   tokens and sends through FCM, and drops tokens FCM says are gone.
-- * Where to send is kept in private.push_config (not reachable through the
--   API). Until a row is there, nothing is sent and everything else works:
--
--     insert into private.push_config(url, secret)
--     values ('https://<railway app>/internal/push', '<PUSH_WEBHOOK_SECRET>');

-- ---------------------------------------------------------------- tokens
create table if not exists public.device_tokens (
  token text primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  platform text not null default 'unknown' check (platform in ('android','ios','web','unknown')),
  updated_at timestamptz not null default now()
);
create index if not exists device_tokens_user_idx on public.device_tokens(user_id);

alter table public.device_tokens enable row level security;
drop policy if exists device_tokens_read on public.device_tokens;
create policy device_tokens_read on public.device_tokens for select to authenticated
  using (user_id = auth.uid());
-- Writes go through the functions below (a token moves to whoever signs in).

create or replace function public.register_device(p_token text, p_platform text default 'unknown')
returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if coalesce(length(p_token), 0) not between 20 and 4096 then
    raise exception 'Invalid device token.';
  end if;
  insert into public.device_tokens(token, user_id, platform, updated_at)
  values (p_token, auth.uid(),
          case when p_platform in ('android','ios','web') then p_platform else 'unknown' end, now())
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
  -- Keep at most 10 phones per user.
  delete from public.device_tokens
   where user_id = auth.uid()
     and token not in (select token from public.device_tokens where user_id = auth.uid()
                       order by updated_at desc limit 10);
end $$;
revoke all on function public.register_device(text, text) from public, anon;
grant execute on function public.register_device(text, text) to authenticated;

create or replace function public.unregister_device(p_token text)
returns void
language sql security definer set search_path = public as $$
  delete from public.device_tokens where token = p_token and user_id = auth.uid();
$$;
revoke all on function public.unregister_device(text) from public, anon;
grant execute on function public.unregister_device(text) to authenticated;

-- ---------------------------------------------------------------- sending
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.push_config (
  id int primary key default 1 check (id = 1),
  url text not null,
  secret text not null
);

do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_net') then
    create extension if not exists pg_net;
  end if;
end $$;

-- Queues one push for a user. Never fails the write that called it.
create or replace function public.send_push(p_user_id uuid, p_title text, p_body text, p_data jsonb)
returns void
language plpgsql security definer set search_path = public as $$
declare
  cfg record;
begin
  if p_user_id is null then return; end if;
  if not exists (select 1 from public.device_tokens where user_id = p_user_id) then return; end if;
  select url, secret into cfg from private.push_config where id = 1;
  if cfg.url is null then return; end if;
  if to_regprocedure('net.http_post(text, jsonb, jsonb, jsonb, integer)') is null then return; end if;

  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 5000)'
    using cfg.url,
          jsonb_build_object('user_id', p_user_id, 'title', left(coalesce(p_title, ''), 200),
                             'body', left(coalesce(p_body, ''), 500), 'data', coalesce(p_data, '{}'::jsonb)),
          jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', cfg.secret);
exception when others then
  raise warning 'send_push failed: %', sqlerrm;
end $$;
revoke all on function public.send_push(uuid, text, text, jsonb) from public, anon, authenticated;

-- Every notification row (orders, owner requests, ...) also goes to the phone.
create or replace function public.notification_push() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform public.send_push(new.user_id, new.title, new.body,
    coalesce(new.data, '{}'::jsonb) || jsonb_build_object('type', new.type, 'notificationId', new.id));
  return new;
end $$;
drop trigger if exists notification_push on public.notifications;
create trigger notification_push after insert on public.notifications
  for each row execute function public.notification_push();

-- A chat message goes to the other member of the chat (no notification row,
-- so the notifications list is not filled with chat messages).
create or replace function public.chat_message_push() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  c record;
  recipient uuid;
  sender_name text;
begin
  select ch.user_id, s.owner_id, s.name as store_name into c
    from public.chats ch join public.stores s on s.id = ch.store_id
   where ch.id = new.chat_id;
  if not found then return new; end if;

  if new.sender_id = c.user_id then
    recipient := c.owner_id;
    select coalesce(nullif(name, ''), 'A customer') into sender_name
      from public.profiles where id = new.sender_id;
  else
    recipient := c.user_id;
    sender_name := c.store_name;
  end if;
  if recipient is null or recipient = new.sender_id then return new; end if;

  perform public.send_push(recipient, sender_name,
    case when new.is_image then 'Sent a photo' else left(new.message, 200) end,
    jsonb_build_object('type', 'chat', 'chatId', new.chat_id));
  return new;
end $$;
drop trigger if exists chat_message_push on public.chat_messages;
create trigger chat_message_push after insert on public.chat_messages
  for each row execute function public.chat_message_push();
