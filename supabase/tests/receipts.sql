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

-- O owner (lapsed), U plain user, A admin, A2 second admin, R reminder owner, W wants to be owner
insert into auth.users(id,email,raw_user_meta_data) values
 ('aaaaaaaa-0000-0000-0000-000000000001','a@t','{"name":"Admin A"}'),
 ('aaaaaaaa-0000-0000-0000-000000000002','a2@t','{"name":"Admin B"}');
update public.profiles set role='Admin' where email in ('a@t','a2@t');
insert into auth.users(id,email,raw_user_meta_data) values
 ('11111111-0000-0000-0000-000000000001','o@t','{"name":"Owner O"}'),
 ('22222222-0000-0000-0000-000000000002','u@t','{"name":"User U"}'),
 ('33333333-0000-0000-0000-000000000003','r@t','{"name":"Owner R"}'),
 ('44444444-0000-0000-0000-000000000004','w@t','{"name":"Wants W","owner_request":true}');

select t_assert('currency is LKR', (select currency='LKR' from public.app_settings where id='default'));
select t_assert('a sign-up with an owner request notifies both admins',
  t_count($$select count(*) from public.notifications where title='New store owner request' and data->>'user_id'='44444444-0000-0000-0000-000000000004'$$)=2);

update public.profiles set role='Owner', store_access=false where email='o@t';
update public.profiles set role='Owner', store_access=true, has_paid=true where email='r@t';
insert into public.stores(id,owner_id,name,is_active) values
 ('b1000000-0000-0000-0000-000000000001','11111111-0000-0000-0000-000000000001','Shop O',false),
 ('b3000000-0000-0000-0000-000000000003','33333333-0000-0000-0000-000000000003','Shop R',true);
select t_assert('a new store notifies admins (waiting for access)',
  t_count($$select count(*) from public.notifications where title='New store registered' and body='Shop O is waiting for access.'$$)=2);
insert into public.payments(user_id, amount, payment_status, paid_at) values
 ('33333333-0000-0000-0000-000000000003', 2500, 'Completed', now() - interval '28 days');

-- receipts: who can send
select set_config('request.jwt.claim.sub','22222222-0000-0000-0000-000000000002',false); set role authenticated;
select t_expect($$insert into public.payment_receipts(amount,image_path) values (2500,'22222222-0000-0000-0000-000000000002/r.jpg')$$, 'row-level security');
reset role;

select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000001',false); set role authenticated;
select t_expect($$insert into public.payment_receipts(amount,image_path) values (2500,'someone-else/r.jpg')$$, 'row-level security');
select t_expect($$insert into public.payment_receipts(amount,image_path,store_id) values (2500,'11111111-0000-0000-0000-000000000001/r.jpg','b3000000-0000-0000-0000-000000000003')$$, 'row-level security');
insert into public.payment_receipts(id,amount,image_path,store_id,status,reviewed_at)
values ('cccccccc-0000-0000-0000-000000000001',2500,'11111111-0000-0000-0000-000000000001/r.jpg','b1000000-0000-0000-0000-000000000001','Approved',now());
select t_assert('owner sees own receipt, forced to Pending',
  (select status='Pending' and reviewed_at is null from public.payment_receipts where id='cccccccc-0000-0000-0000-000000000001'));
select t_expect($$insert into public.payment_receipts(amount,image_path) values (2500,'11111111-0000-0000-0000-000000000001/r2.jpg')$$, 'payment_receipts_one_pending');
update public.payment_receipts set status='Approved' where id='cccccccc-0000-0000-0000-000000000001';
select t_expect($$select public.review_payment_receipt('cccccccc-0000-0000-0000-000000000001', true)$$, 'Only an admin');
insert into storage.objects(bucket_id,name) values ('payment-receipts','11111111-0000-0000-0000-000000000001/r.jpg');
select t_expect($$insert into storage.objects(bucket_id,name) values ('payment-receipts','22222222-0000-0000-0000-000000000002/x.jpg')$$, 'row-level security');
reset role;
select t_assert('owner cannot approve by update (no update policy)',
  (select status='Pending' from public.payment_receipts where id='cccccccc-0000-0000-0000-000000000001'));
select t_assert('a receipt notifies both admins',
  t_count($$select count(*) from public.notifications where title='Payment receipt to check'$$)=2);

select set_config('request.jwt.claim.sub','22222222-0000-0000-0000-000000000002',false); set role authenticated;
select t_assert('another user cannot see the receipt', t_count($$select count(*) from public.payment_receipts$$)=0);
select t_assert('another user cannot see the receipt image',
  t_count($$select count(*) from storage.objects where bucket_id='payment-receipts'$$)=0);
reset role;

-- admin approves
select set_config('request.jwt.claim.sub','aaaaaaaa-0000-0000-0000-000000000001',false); set role authenticated;
select t_assert('admin sees the receipt and its image',
  t_count($$select count(*) from public.payment_receipts$$)=1
  and t_count($$select count(*) from storage.objects where bucket_id='payment-receipts'$$)=1);
select public.review_payment_receipt('cccccccc-0000-0000-0000-000000000001', true);
select t_expect($$select public.review_payment_receipt('cccccccc-0000-0000-0000-000000000001', false)$$, 'already approved');
reset role;
select t_assert('approve: receipt Approved by the admin',
  (select status='Approved' and reviewed_by='aaaaaaaa-0000-0000-0000-000000000001' from public.payment_receipts where id='cccccccc-0000-0000-0000-000000000001'));
select t_assert('approve: Completed payment in LKR recorded',
  (select count(*)=1 and min(currency)='LKR' and min(amount)=2500 from public.payments where user_id='11111111-0000-0000-0000-000000000001' and payment_status='Completed'));
select t_assert('approve: access on and store shown',
  (select store_access and has_paid from public.profiles where email='o@t')
  and (select is_active from public.stores where name='Shop O'));
select t_assert('approve: owner told',
  t_count($$select count(*) from public.notifications where user_id='11111111-0000-0000-0000-000000000001' and title='Payment approved'$$)=1);

-- reject with a reason
select set_config('request.jwt.claim.sub','11111111-0000-0000-0000-000000000001',false); set role authenticated;
insert into public.payment_receipts(id,amount,image_path) values ('cccccccc-0000-0000-0000-000000000002',2500,'11111111-0000-0000-0000-000000000001/r3.jpg');
reset role;
select set_config('request.jwt.claim.sub','aaaaaaaa-0000-0000-0000-000000000002',false); set role authenticated;
select public.review_payment_receipt('cccccccc-0000-0000-0000-000000000002', false, 'Amount does not match.');
reset role;
select t_assert('reject: status and reason saved, owner told with the reason',
  (select status='Rejected' and reject_reason='Amount does not match.' from public.payment_receipts where id='cccccccc-0000-0000-0000-000000000002')
  and t_count($$select count(*) from public.notifications where user_id='11111111-0000-0000-0000-000000000001' and body like 'Amount does not match.%'$$)=1);

-- daily jobs
update public.payments set paid_at = now() - interval '31 days' where user_id='11111111-0000-0000-0000-000000000001';
select set_config('request.jwt.claim.sub','',false);
select t_assert('daily run: 1 reminder, 1 owner expired, 1 store hidden',
  (select r->>'reminders'='1' and r->>'expired_owners'='1' and r->>'stores_hidden'='1' from (select public.run_daily_jobs() r) x));
select t_assert('daily run: reminder sent to the owner ending in 2 days',
  t_count($$select count(*) from public.notifications where user_id='33333333-0000-0000-0000-000000000003' and title='Store access ends soon'$$)=1);
select t_assert('daily run: lapsed owner told and hidden',
  t_count($$select count(*) from public.notifications where user_id='11111111-0000-0000-0000-000000000001' and title='Store access ended'$$)=1
  and not (select is_active from public.stores where name='Shop O'));
select t_assert('daily run: admins get one summary each',
  t_count($$select count(*) from public.notifications where title='Daily summary'$$)=2);
select t_assert('daily run: a second run the same day is skipped',
  (select (public.run_daily_jobs())->>'skipped' = 'true'));
set role authenticated;
select t_expect($$select public.run_daily_jobs()$$, 'permission denied');
reset role;
