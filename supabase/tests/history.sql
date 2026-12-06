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

-- C customer, B owner (access), L owner (lapsed), D admin
insert into auth.users(id,email) values
 ('11111111-0000-0000-0000-00000000000a','c@t'),('33333333-0000-0000-0000-00000000000c','b@t'),
 ('55555555-0000-0000-0000-00000000000e','l@t'),('44444444-0000-0000-0000-00000000000d','d@t');
update public.profiles set role='Admin' where email='d@t';
update public.profiles set role='Owner', store_access=true, has_paid=true where email='b@t';
update public.profiles set role='Owner', store_access=false where email='l@t';
insert into public.stores(id,owner_id,name,registration_amount) values
 ('b1000000-0000-0000-0000-000000000001','33333333-0000-0000-0000-00000000000c','Shop B',3000),
 ('b5000000-0000-0000-0000-000000000005','55555555-0000-0000-0000-00000000000e','Shop L',null);
insert into public.products(id,store_id,name,price,quantity) values
 ('c1000000-0000-0000-0000-000000000001','b1000000-0000-0000-0000-000000000001','Tea',100,10),
 ('c5000000-0000-0000-0000-000000000005','b5000000-0000-0000-0000-000000000005','Cake',50,5);
insert into public.payments(user_id,store_id,amount,payment_status) values
 ('33333333-0000-0000-0000-00000000000c','b1000000-0000-0000-0000-000000000001',3000,'Completed');

-- 1. history survives deletes
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
select public.place_order('b1000000-0000-0000-0000-000000000001','[{"product_id":"c1000000-0000-0000-0000-000000000001","quantity":2}]','Pickup') is not null;
reset role;
select t_assert('a new order remembers the store name', (select store_name='Shop B' from public.orders));
select set_config('request.jwt.claim.sub','33333333-0000-0000-0000-00000000000c',false); set role authenticated;
delete from public.stores where id='b1000000-0000-0000-0000-000000000001';
reset role;
select t_assert('the owner deleting their store keeps the customer''s order (store link cleared)',
  (select count(*)=1 and bool_and(store_id is null) and min(store_name)='Shop B' from public.orders));
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-00000000000a',false); set role authenticated;
select t_assert('the customer still sees that order and its items',
  t_count($$select count(*) from public.orders o join public.order_items i on i.order_id=o.id$$)=1);
reset role;
select set_config('request.jwt.claim.sub','',false);
delete from auth.users where id='11111111-0000-0000-0000-00000000000a';
select t_assert('deleting the customer''s account keeps the order for the books', (select count(*) from public.orders)=1);
delete from auth.users where id='33333333-0000-0000-0000-00000000000c';
select t_assert('deleting the owner''s account keeps their payment', (select count(*) from public.payments)=1);

-- 2. registration fee
select set_config('request.jwt.claim.sub','55555555-0000-0000-0000-00000000000e',false); set role authenticated;
update public.stores set registration_amount=1, description='new' where id='b5000000-0000-0000-0000-000000000005';
reset role;
select t_assert('an owner can edit their store but not its registration fee',
  (select registration_amount is null and description='new' from public.stores where id='b5000000-0000-0000-0000-000000000005'));

-- 3. lapsed owners
select set_config('request.jwt.claim.sub','55555555-0000-0000-0000-00000000000e',false); set role authenticated;
update public.products set price=1 where id='c5000000-0000-0000-0000-000000000005';
select t_expect($$insert into public.products(store_id,name,price) values ('b5000000-0000-0000-0000-000000000005','New',5)$$, 'row-level security');
select t_expect($$insert into public.store_videos(store_id,url) values ('b5000000-0000-0000-0000-000000000005','https://youtu.be/x')$$, 'row-level security');
reset role;
select t_assert('an owner whose access lapsed cannot change products',
  (select price=50 from public.products where id='c5000000-0000-0000-0000-000000000005'));
select set_config('request.jwt.claim.sub','',false);
update public.profiles set store_access=true where email='l@t';
select set_config('request.jwt.claim.sub','55555555-0000-0000-0000-00000000000e',false); set role authenticated;
update public.products set price=60 where id='c5000000-0000-0000-0000-000000000005';
reset role;
select t_assert('with access again they can', (select price=60 from public.products where id='c5000000-0000-0000-0000-000000000005'));
select set_config('request.jwt.claim.sub','',false);

-- 4. value checks
select t_expect($$update public.products set price=-1 where id='c5000000-0000-0000-0000-000000000005'$$, 'products_price_check');
select t_expect($$update public.products set quantity=-1 where id='c5000000-0000-0000-0000-000000000005'$$, 'products_quantity_check');
select t_expect($$update public.products set discount=150 where id='c5000000-0000-0000-0000-000000000005'$$, 'products_discount_check');
select t_expect($$update public.orders set status='Lost'$$, 'orders_status_check');
select t_expect($$update public.payments set payment_status='Maybe'$$, 'payments_status_check');

-- 5. updated_at
update public.products set updated_at = now() - interval '1 day' where id='c5000000-0000-0000-0000-000000000005';
update public.products set name='Cake 2' where id='c5000000-0000-0000-0000-000000000005';
select t_assert('updated_at moves on every change',
  (select updated_at > now() - interval '1 minute' from public.products where id='c5000000-0000-0000-0000-000000000005'));

-- 6. recommendations skip hidden stores
update public.stores set is_active=false where id='b5000000-0000-0000-0000-000000000005';
select t_assert('recommendations skip products of hidden stores',
  (select count(*) from public.recommend_products('55555555-0000-0000-0000-00000000000e', 10))=0);
update public.stores set is_active=true where id='b5000000-0000-0000-0000-000000000005';
select t_assert('and show them again when the store is live',
  (select count(*) from public.recommend_products('55555555-0000-0000-0000-00000000000e', 10))=1);

-- 7. chat
insert into auth.users(id,email) values ('66666666-0000-0000-0000-00000000000f','f@t'),('77777777-0000-0000-0000-000000000007','x@t');
insert into public.chats(id,user_id,store_id) values ('ca000000-0000-0000-0000-00000000000a','66666666-0000-0000-0000-00000000000f','b5000000-0000-0000-0000-000000000005');
select set_config('request.jwt.claim.sub','55555555-0000-0000-0000-00000000000e',false); set role authenticated;
select public.touch_last_active();
insert into public.chat_messages(chat_id,sender_id,message) values ('ca000000-0000-0000-0000-00000000000a','55555555-0000-0000-0000-00000000000e','Hello from the shop');
update public.chats set last_message='edited' where id='ca000000-0000-0000-0000-00000000000a';
reset role;
select t_assert('the owner can reply as themself and the preview follows the message, not a direct edit',
  (select last_message='Hello from the shop' from public.chats where id='ca000000-0000-0000-0000-00000000000a'));
select set_config('request.jwt.claim.sub','66666666-0000-0000-0000-00000000000f',false); set role authenticated;
select t_assert('the customer sees when the owner was last active',
  (select public.chat_partner_last_seen('ca000000-0000-0000-0000-00000000000a') > now() - interval '1 minute'));
reset role;
select set_config('request.jwt.claim.sub','77777777-0000-0000-0000-000000000007',false); set role authenticated;
select t_assert('someone outside the chat sees nothing',
  (select public.chat_partner_last_seen('ca000000-0000-0000-0000-00000000000a') is null));
reset role;
