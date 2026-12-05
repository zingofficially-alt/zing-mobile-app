\pset format unaligned
\pset tuples_only on
grant usage on schema storage to authenticated;
grant all on storage.objects to authenticated;
create or replace function public.t_assert(label text, cond boolean) returns text language sql as $$
  select case when cond then 'ok   ' else 'FAIL ' end || label $$;
create or replace function public.t_expect(q text, pat text) returns text language plpgsql as $$
begin execute q; return 'FAIL (no error): ' || q;
exception when others then
  if sqlerrm ilike '%' || pat || '%' then return 'ok  (' || sqlerrm || ')'; end if;
  return 'FAIL (wrong error "' || sqlerrm || '"): ' || q; end $$;
create or replace function public.t_count(q text) returns int language plpgsql as $$
declare n int; begin execute q into n; return n; end $$;

-- U plain user, W wants to be an owner, B owner, D admin
insert into auth.users(id,email,raw_user_meta_data) values
 ('11111111-0000-0000-0000-00000000000a','u@t','{"name":"U"}'),
 ('22222222-0000-0000-0000-00000000000b','w@t','{"name":"W","owner_request":true}'),
 ('33333333-0000-0000-0000-00000000000c','b@t','{}'),
 ('44444444-0000-0000-0000-00000000000d','d@t','{}');
update public.profiles set role='Admin' where email='d@t';
update public.profiles set role='Owner', store_access=true, has_paid=true where email='b@t';
update public.app_settings set registration_amount=2500, currency='LKR' where id='default';
insert into public.stores(id,owner_id,name,registration_amount) values
 ('b1000000-0000-0000-0000-000000000001','33333333-0000-0000-0000-00000000000c','Shop B',1);

-- 1. nobody can make themself an admin
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
delete from public.profiles where id='11111111-0000-0000-0000-00000000000a';
select t_assert('a user cannot delete their own profile row',
  t_count($$select count(*) from public.profiles where id='11111111-0000-0000-0000-00000000000a'$$)=1);
select t_expect($$insert into public.profiles(id,role,store_access,has_paid) values ('11111111-0000-0000-0000-00000000000a','Admin',true,true)$$, 'row-level security');
update public.profiles set role='Admin', store_access=true, owner_requested=true, name='U2' where id='11111111-0000-0000-0000-00000000000a';
reset role;
select t_assert('a user can edit their name and ask to become an owner, but not change role or access',
  (select role='User' and not store_access and owner_requested and name='U2' from public.profiles where email='u@t'));
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false);
-- the insert guard itself (even if a policy ever allowed it)
insert into auth.users(id,email) values ('55555555-0000-0000-0000-00000000000e','e@t');
delete from public.profiles where id='55555555-0000-0000-0000-00000000000e';
insert into public.profiles(id,role,store_access,has_paid) values ('55555555-0000-0000-0000-00000000000e','Admin',true,true);
select t_assert('a profile inserted while signed in as a non-admin is always a plain user',
  (select role='User' and not store_access and not has_paid from public.profiles where id='55555555-0000-0000-0000-00000000000e'));
select set_config('request.jwt.claim.sub','',false);

-- 2. owner requests
select t_assert('the sign-up choice "Restaurant Owner" is saved as a request',
  (select owner_requested and role='User' from public.profiles where email='w@t'));
select t_assert('a plain sign-up has no request',
  (select not owner_requested from public.profiles where email='b@t'));
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
select t_expect($$select public.review_owner_request('22222222-0000-0000-0000-00000000000b', true)$$, 'Only an admin');
reset role;
select set_config('request.jwt.claim.sub','44444444-0000-0000-0000-00000000000d',false); set role authenticated;
select public.review_owner_request('22222222-0000-0000-0000-00000000000b', true);
select public.review_owner_request('11111111-0000-0000-0000-00000000000a', false);
reset role;
select t_assert('approving makes the user an Owner and clears the request',
  (select role='Owner' and not owner_requested and not store_access from public.profiles where email='w@t'));
select t_assert('declining keeps the user a plain user and clears the request',
  (select role='User' and not owner_requested from public.profiles where email='u@t'));
select t_assert('both users were notified',
  (select count(*) from public.notifications where user_id in ('22222222-0000-0000-0000-00000000000b','11111111-0000-0000-0000-00000000000a'))=2);
select set_config('request.jwt.claim.sub','22222222-0000-0000-0000-00000000000b',false); set role authenticated;
select t_expect($$insert into public.stores(owner_id,name) values ('22222222-0000-0000-0000-00000000000b','Too soon')$$, 'row-level security');
reset role;

-- 3. storage: upsert into a public bucket needs SELECT on the object
select set_config('request.jwt.claim.sub','33333333-0000-0000-0000-00000000000c',false); set role authenticated;
insert into storage.objects(bucket_id,name,owner_id) values ('product-images','products/p1.jpg','33333333-0000-0000-0000-00000000000c');
select t_assert('an owner can see the product image they uploaded (needed for upsert)',
  t_count($$select count(*) from storage.objects where bucket_id='product-images' and name='products/p1.jpg'$$)=1);
reset role;
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
select t_assert('chat images stay private to chat members',
  t_count($$select count(*) from storage.objects where bucket_id='chat-images'$$)=0);
reset role;

-- 4. store access
select set_config('request.jwt.claim.sub','33333333-0000-0000-0000-00000000000c',false); set role authenticated;
select t_expect($$select public.set_store_access('33333333-0000-0000-0000-00000000000c', true)$$, 'Only an admin');
reset role;
select set_config('request.jwt.claim.sub','44444444-0000-0000-0000-00000000000d',false); set role authenticated;
select public.set_store_access('33333333-0000-0000-0000-00000000000c', false);
reset role;
select t_assert('revoking hides the owner''s stores and removes access',
  (select not is_active from public.stores where id='b1000000-0000-0000-0000-000000000001')
  and (select not store_access and not has_paid from public.profiles where email='b@t'));
select t_assert('revoking records no payment', (select count(*) from public.payments)=0);
select set_config('request.jwt.claim.sub','',false);
select public.expire_store_access();
select t_assert('the stores stay hidden after the daily job',
  (select not is_active from public.stores where id='b1000000-0000-0000-0000-000000000001'));
select set_config('request.jwt.claim.sub','44444444-0000-0000-0000-00000000000d',false); set role authenticated;
select public.set_store_access('33333333-0000-0000-0000-00000000000c', true);
reset role;
select t_assert('approving records one Completed payment at the app-wide fee, not the store''s own figure',
  (select count(*)=1 and min(amount)=2500 and min(currency)='LKR' and bool_and(payment_status='Completed') from public.payments));
select t_assert('approving shows the stores again and gives access',
  (select is_active from public.stores where id='b1000000-0000-0000-0000-000000000001')
  and (select store_access and has_paid from public.profiles where email='b@t'));
select set_config('request.jwt.claim.sub','',false);
select public.expire_store_access();
select t_assert('a fresh approval survives the daily job',
  (select store_access from public.profiles where email='b@t'));
