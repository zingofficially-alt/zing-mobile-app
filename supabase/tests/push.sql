\pset format unaligned
\pset tuples_only on
create or replace function public.t_assert(label text, cond boolean) returns text language sql as $$
  select case when cond then 'ok   ' else 'FAIL ' end || label $$;
create or replace function public.t_expect(q text, pat text) returns text language plpgsql as $$
begin execute q; return 'FAIL (no error): ' || q;
exception when others then
  if sqlerrm ilike '%' || pat || '%' then return 'ok  (' || sqlerrm || ')'; end if;
  return 'FAIL (wrong error "' || sqlerrm || '"): ' || q; end $$;
create or replace function public.t_count(q text) returns int language plpgsql as $$
declare n int; begin execute q into n; return n; end $$;

-- A stand-in for pg_net that records what would be sent.
create schema if not exists net;
create table net.sent(url text, body jsonb, headers jsonb);
create function net.http_post(url text, body jsonb default '{}', params jsonb default '{}',
                              headers jsonb default '{}', timeout_milliseconds int default 5000)
returns bigint language sql as $$ insert into net.sent values (url, body, headers); select 1::bigint $$;

-- C customer, B owner, X someone else
insert into auth.users(id,email) values
 ('11111111-0000-0000-0000-00000000000a','c@t'),('33333333-0000-0000-0000-00000000000c','b@t'),
 ('77777777-0000-0000-0000-000000000007','x@t');
update public.profiles set name='Cara' where email='c@t';
update public.profiles set role='Owner', store_access=true where email='b@t';
insert into public.stores(id,owner_id,name) values ('b1000000-0000-0000-0000-000000000001','33333333-0000-0000-0000-00000000000c','Shop B');
insert into public.products(id,store_id,name,price,quantity) values ('c1000000-0000-0000-0000-000000000001','b1000000-0000-0000-0000-000000000001','Tea',100,10);

-- tokens
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
select public.register_device('customer-phone-token-0000000001', 'android');
select t_expect($$insert into public.device_tokens(token,user_id) values ('sneaky-token-000000000000001','33333333-0000-0000-0000-00000000000c')$$, 'row-level security');
select t_expect($$select public.register_device('short','ios')$$, 'Invalid device token');
reset role;
select set_config('request.jwt.claim.sub','33333333-0000-0000-0000-00000000000c',false); set role authenticated;
select public.register_device('owner-phone-token-000000000001', 'ios');
select t_assert('a user sees only their own tokens', t_count($$select count(*) from public.device_tokens$$)=1);
reset role;
select set_config('request.jwt.claim.sub','',false);
select t_assert('both phones are registered', (select count(*) from public.device_tokens)=2);

-- nothing is sent until push_config is filled in
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
select public.place_order('b1000000-0000-0000-0000-000000000001','[{"product_id":"c1000000-0000-0000-0000-000000000001","quantity":1}]','Pickup') is not null;
reset role;
select t_assert('without push_config nothing is sent, and the order still goes through',
  (select count(*) from net.sent)=0 and (select count(*) from public.orders)=1);

insert into private.push_config(url, secret) values ('https://api.example/internal/push', 's3cret');

-- a notification row is pushed
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
select public.place_order('b1000000-0000-0000-0000-000000000001','[{"product_id":"c1000000-0000-0000-0000-000000000001","quantity":1}]','Pickup') is not null;
reset role;
select t_assert('a new order pushes to the store owner, with the secret header',
  (select count(*)=1 and bool_and(body->>'user_id'='33333333-0000-0000-0000-00000000000c'
     and body->>'title'='New order' and body->'data'->>'type'='order' and headers->>'x-push-secret'='s3cret'
     and url='https://api.example/internal/push') from net.sent));

-- chat messages
insert into public.chats(id,user_id,store_id) values ('ca000000-0000-0000-0000-00000000000a','11111111-0000-0000-0000-00000000000a','b1000000-0000-0000-0000-000000000001');
delete from net.sent;
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
insert into public.chat_messages(chat_id,sender_id,message) values ('ca000000-0000-0000-0000-00000000000a','11111111-0000-0000-0000-00000000000a','Is the tea fresh?');
reset role;
select set_config('request.jwt.claim.sub','33333333-0000-0000-0000-00000000000c',false); set role authenticated;
insert into public.chat_messages(chat_id,sender_id,message,is_image) values ('ca000000-0000-0000-0000-00000000000a','33333333-0000-0000-0000-00000000000c','ca000000-0000-0000-0000-00000000000a/1.jpg',true);
reset role;
select t_assert('a customer''s message goes to the owner, titled with the customer''s name',
  exists(select 1 from net.sent where body->>'user_id'='33333333-0000-0000-0000-00000000000c'
         and body->>'title'='Cara' and body->>'body'='Is the tea fresh?' and body->'data'->>'chatId'='ca000000-0000-0000-0000-00000000000a'));
select t_assert('the owner''s photo goes to the customer, titled with the store name',
  exists(select 1 from net.sent where body->>'user_id'='11111111-0000-0000-0000-00000000000a'
         and body->>'title'='Shop B' and body->>'body'='Sent a photo'));
select t_assert('chat messages add no notification rows',
  (select count(*) from public.notifications where type='chat')=0);

-- users with no phone registered cost nothing
delete from net.sent;
select set_config('request.jwt.claim.sub','',false);
insert into public.notifications(user_id,title) values ('77777777-0000-0000-0000-000000000007','Hi');
select t_assert('no push is queued for a user without a registered phone', (select count(*) from net.sent)=0);

-- unregister and account deletion
select set_config('request.jwt.claim.sub','33333333-0000-0000-0000-00000000000c',false); set role authenticated;
select public.unregister_device('customer-phone-token-0000000001');
select public.unregister_device('owner-phone-token-000000000001');
reset role;
select t_assert('a user can remove only their own token',
  (select string_agg(token, ',') from public.device_tokens)='customer-phone-token-0000000001');
select set_config('request.jwt.claim.sub','33333333-0000-0000-0000-00000000000c',false); set role authenticated;
select public.register_device('customer-phone-token-0000000001', 'ios');
reset role;
select t_assert('a phone that signs in as someone else moves to that account',
  (select user_id='33333333-0000-0000-0000-00000000000c' from public.device_tokens));
select set_config('request.jwt.claim.sub','',false);
delete from auth.users where id='33333333-0000-0000-0000-00000000000c';
select t_assert('deleting an account removes its tokens', (select count(*) from public.device_tokens)=0);

-- a broken sender never blocks the write
create or replace function net.http_post(url text, body jsonb default '{}', params jsonb default '{}',
                              headers jsonb default '{}', timeout_milliseconds int default 5000)
returns bigint language sql as $$ select 1/0 $$;
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
select public.register_device('customer-phone-token-0000000002', 'android');
reset role;
select set_config('request.jwt.claim.sub','',false);
insert into public.notifications(user_id,title) values ('11111111-0000-0000-0000-00000000000a','Still saved');
select t_assert('if sending fails the notification is still saved',
  exists(select 1 from public.notifications where title='Still saved'));
select t_assert('the private config is not readable by app users',
  not has_table_privilege('authenticated', 'private.push_config', 'select'));
