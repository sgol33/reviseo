-- Test d'intégration après la migration 202701010007, sur un projet de développement.
begin;
insert into auth.users(id,aud,role,email)
values ('f0000000-0000-4000-8000-000000000001','authenticated','authenticated','flash-a@example.invalid'),
       ('f0000000-0000-4000-8000-000000000002','authenticated','authenticated','flash-b@example.invalid'),
       ('f0000000-0000-4000-8000-000000000003','authenticated','authenticated','flash-admin@example.invalid');
update public.profiles set role='admin' where user_id='f0000000-0000-4000-8000-000000000003';
set local role authenticated;
select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"f0000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
insert into public.flash_decks(id,version,deck) values ('test-flash',1,'{"id":"test-flash","version":1,"cards":[{"id":"a"}]}');
select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"f0000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$ begin
  if not exists(select 1 from public.flash_decks where id='test-flash') then raise exception 'Paquet inaccessible'; end if;
  begin
    insert into public.flash_decks values ('test-false',1,'{"id":"test-false","version":1,"cards":[{}]}');
    raise exception 'Publication illégitime';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.flash_attempts(id,user_id,deck_key,level,total,first_correct,unresolved,seen)
    values ('f0000000-0000-4000-8000-000000000010','f0000000-0000-4000-8000-000000000002','test-flash@1',3,1,'[]','[]','{}');
    raise exception 'Usurpation possible';
  exception when insufficient_privilege then null; end;
end $$;
insert into public.flash_attempts(id,user_id,deck_key,level,total,first_correct,unresolved,seen)
values ('f0000000-0000-4000-8000-000000000011',auth.uid(),'test-flash@1',3,1,'["test-flash@1:a"]','[]','{}');
select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"f0000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$ begin
  if exists(select 1 from public.flash_attempts where id='f0000000-0000-4000-8000-000000000011') then raise exception 'Une tentative étrangère est visible'; end if;
end $$;
select set_config('request.jwt.claim.sub','f0000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"f0000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$ begin
  if not exists(select 1 from public.flash_attempts where id='f0000000-0000-4000-8000-000000000011') then raise exception 'Suivi admin inaccessible'; end if;
  begin
    update public.flash_attempts set total=2 where id='f0000000-0000-4000-8000-000000000011';
    raise exception 'Modification interdite';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
set local role anon;
do $$ begin
  begin
    perform * from public.flash_decks;
    raise exception 'Lecture anonyme possible';
  exception when insufficient_privilege then null; end;
end $$;
rollback;
