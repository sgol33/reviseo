-- v0.8 - tirages, isolation et historique. Données fictives, ROLLBACK.
begin;
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('c8000000-0000-4000-8000-000000000001','authenticated','authenticated','reviseo-pool-admin@example.invalid','{}'),
 ('c8000000-0000-4000-8000-000000000002','authenticated','authenticated','reviseo-pool-student@example.invalid','{}'),
 ('c8000000-0000-4000-8000-000000000003','authenticated','authenticated','reviseo-pool-other@example.invalid','{}');
update public.profiles set role='admin' where user_id='c8000000-0000-4000-8000-000000000001';
select set_config('reviseo.pool',jsonb_build_object('schemaVersion',2,'id','test-pool','version',1,
 'title','Tirage test','educationLevel','Niveau test 8','subject','Matière test 8','chapter','Chapitre test 8',
 'difficulty',1,'drawCount',4,'questions',(select jsonb_agg(jsonb_build_object(
 'id','q'||n,'type','true_false','prompt','Énoncé '||n,'answer',true,'explanation','Test.',
 'skills',jsonb_build_array('skill-'||n%2)) order by n) from generate_series(1,20) n))::text,true);
set local role anon;
do $$ begin
  begin perform public.get_catalog_v3(); raise exception 'ANON CATALOG'; exception when insufficient_privilege then null; end;
  begin perform public.start_quiz_draw('c8000000-0000-4000-8000-000000000010','test-pool',1); raise exception 'ANON DRAW'; exception when insufficient_privilege then null; end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','c8000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"c8000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$ declare j jsonb:=current_setting('reviseo.pool')::jsonb; bad jsonb; r jsonb;
begin
  for bad in select unnest(array[j||'{"drawCount":20}',j||'{"drawCount":0}',j||'{"drawCount":2.5}',j||'{"drawCount":"4"}']) loop
    begin perform public.import_quiz(bad); raise exception 'BAD DRAW ACCEPTED'; exception when sqlstate '22023' then null; end;
  end loop;
  r:=public.import_quiz(j);
  if r->>'questionCount'<>'20' then raise exception 'IMPORT COUNT'; end if;
end $$;
select set_config('request.jwt.claim.sub','c8000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"c8000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$ declare q jsonb; payload jsonb; bad jsonb; r jsonb; k text; absent text;
begin
  if exists(select 1 from jsonb_array_elements(public.get_catalog_v2()) i where i->>'id'='test-pool')
    or public.get_quiz_v2('test-pool',1) is not null then raise exception 'LEGACY POOL VISIBLE'; end if;
  if not exists(select 1 from jsonb_array_elements(public.get_catalog_v3()) i where i->>'id'='test-pool' and i->>'drawCount'='4' and i->>'questionCount'='20') then raise exception 'POOL META'; end if;
  q:=public.start_quiz_draw('c8000000-0000-4000-8000-000000000010','test-pool',1);
  if jsonb_array_length(q->'questions')<>4 or (select count(distinct x->>'id') from jsonb_array_elements(q->'questions') x)<>4 then raise exception 'DRAW SIZE'; end if;
  if (select count(*) from jsonb_array_elements(q->'questions') x where x->'skills'->>0='skill-0')<>2 then raise exception 'DRAW BALANCE'; end if;
  if exists(select 1 from jsonb_array_elements(q->'questions') x where x ? 'answer' or x ? 'explanation') then raise exception 'ANSWER LEAK'; end if;
  if q is distinct from public.start_quiz_draw('c8000000-0000-4000-8000-000000000010','test-pool',1) then raise exception 'DRAW RETRY'; end if;
  select jsonb_object_agg(x->>'id',true), min(x->>'id') into payload,k from jsonb_array_elements(q->'questions') x;
  select 'q'||n into absent from generate_series(1,20) n where not payload ? ('q'||n) limit 1;
  bad:=(payload-k)||jsonb_build_object(absent,true);
  begin perform public.submit_quiz('c8000000-0000-4000-8000-000000000011','test-pool',1,payload); raise exception 'UNISSUED DRAW'; exception when sqlstate '22023' then null; end;
  begin perform public.submit_quiz('c8000000-0000-4000-8000-000000000010','test-pool',1,bad); raise exception 'WRONG QUESTIONS'; exception when sqlstate '22023' then null; end;
  begin perform * from reviseo_private.pending_draws; raise exception 'PRIVATE DRAW READ'; exception when insufficient_privilege then null; end;
  perform set_config('reviseo.draw_payload',payload::text,true);
end $$;
select set_config('request.jwt.claim.sub','c8000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"c8000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$ begin
  begin perform public.start_quiz_draw('c8000000-0000-4000-8000-000000000010','test-pool',1); raise exception 'OTHER DRAW START'; exception when sqlstate '22023' then null; end;
  begin perform public.submit_quiz('c8000000-0000-4000-8000-000000000010','test-pool',1,current_setting('reviseo.draw_payload')::jsonb); raise exception 'OTHER DRAW SUBMIT'; exception when sqlstate '22023' then null; end;
end $$;
select set_config('request.jwt.claim.sub','c8000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"c8000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$ declare r jsonb; r2 jsonb; payload jsonb:=current_setting('reviseo.draw_payload')::jsonb; q jsonb;
begin
  r:=public.submit_quiz('c8000000-0000-4000-8000-000000000010','test-pool',1,payload);
  if r->>'score'<>'4' or r->>'total'<>'4' or jsonb_array_length(r->'answers')<>4 then raise exception 'POOL SCORE'; end if;
  r2:=public.submit_quiz('c8000000-0000-4000-8000-000000000010','test-pool',1,payload);
  if r2 is distinct from r then raise exception 'POOL IDEMPOTENCE'; end if;
  q:=public.start_quiz_draw('c8000000-0000-4000-8000-000000000012','test-pool',1);
  perform public.start_quiz_draw('c8000000-0000-4000-8000-000000000013','test-pool',1);
  begin perform public.submit_quiz('c8000000-0000-4000-8000-000000000012','test-pool',1,payload); raise exception 'REPLACED DRAW'; exception when sqlstate '22023' then null; end;
end $$;
select set_config('request.jwt.claim.sub','c8000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"c8000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$ declare r jsonb; p jsonb;
begin
  r:=public.get_student_attempt('c8000000-0000-4000-8000-000000000002','c8000000-0000-4000-8000-000000000010');
  if jsonb_array_length(r->'questions')<>4 or r->'result'->>'total'<>'4' then raise exception 'HISTORICAL DRAW'; end if;
  p:=public.get_student_progress('c8000000-0000-4000-8000-000000000002');
  if p->>'total'<>'4' or p->>'correct'<>'4' then raise exception 'PROGRESS DRAW'; end if;
end $$;
reset role;
select 'OK — tirage équilibré, isolation, refus des réponses hors tirage, idempotence et historique' as result;
rollback;
