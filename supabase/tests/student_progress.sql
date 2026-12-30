-- Suivi v0.7 : comptes fictifs, aucune modification persistante.
begin;
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('c3000000-0000-4000-8000-000000000001','authenticated','authenticated','reviseo-progress-a@example.invalid','{}'),
 ('c3000000-0000-4000-8000-000000000002','authenticated','authenticated','reviseo-progress-b@example.invalid','{}'),
 ('c3000000-0000-4000-8000-000000000003','authenticated','authenticated','reviseo-progress-empty@example.invalid','{}'),
 ('c3000000-0000-4000-8000-000000000004','authenticated','authenticated','reviseo-progress-teacher@example.invalid','{}'),
 ('c3000000-0000-4000-8000-000000000005','authenticated','authenticated','reviseo-progress-admin@example.invalid','{}');
update public.profiles set role='teacher' where user_id='c3000000-0000-4000-8000-000000000004';
update public.profiles set role='admin' where user_id='c3000000-0000-4000-8000-000000000005';
select set_config('reviseo.progress_quiz',
'{"schemaVersion":2,"id":"test-suivi-v07","version":1,"title":"Test suivi","educationLevel":"Seconde","subject":"Matière test suivi","chapter":"Chapitre test suivi","difficulty":1,"questions":[{"id":"q1","type":"true_false","prompt":"Ancien énoncé","answer":true,"explanation":"Explication 1","skills":["ancienne-notion","commun"]},{"id":"q2","type":"numeric","prompt":"Deux","answer":2,"explanation":"Explication 2","skills":["commun"]}]}',true);

set local role anon;
do $$ begin
  begin perform public.list_students();
    raise exception 'Échec : liste accessible anonymement';
  exception when insufficient_privilege then null; end;
  begin perform public.get_student_progress('c3000000-0000-4000-8000-000000000001');
    raise exception 'Échec : progression accessible anonymement';
  exception when insufficient_privilege then null; end;
  begin perform public.get_student_attempt('c3000000-0000-4000-8000-000000000001','c3000000-0000-4000-8000-000000000010');
    raise exception 'Échec : détail accessible anonymement';
  exception when insufficient_privilege then null; end;
end $$;
reset role;

set local role authenticated;
select set_config('request.jwt.claim.sub','c3000000-0000-4000-8000-000000000005',true);
select set_config('request.jwt.claims','{"sub":"c3000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
select public.import_quiz(current_setting('reviseo.progress_quiz')::jsonb);
select set_config('request.jwt.claim.sub','c3000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"c3000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
select public.submit_quiz('c3000000-0000-4000-8000-000000000010','test-suivi-v07',1,'{"q1":false,"q2":"2"}');

-- L'élève ne peut pas appeler le suivi, même en fournissant son propre ID.
do $$ begin
  begin perform public.list_students();
    raise exception 'Échec : élève peut lister les comptes';
  exception when insufficient_privilege then null; end;
  begin perform public.get_student_progress('c3000000-0000-4000-8000-000000000001');
    raise exception 'Échec : élève peut appeler le suivi admin';
  exception when insufficient_privilege then null; end;
  begin perform reviseo_private.student_progress('c3000000-0000-4000-8000-000000000002');
    raise exception 'Échec : fonction privée accessible sans rôle';
  exception when insufficient_privilege then null; end;
  begin perform public.get_student_attempt('c3000000-0000-4000-8000-000000000001','c3000000-0000-4000-8000-000000000010');
    raise exception 'Échec : élève peut consulter le détail administratif';
  exception when insufficient_privilege then null; end;
end $$;

-- La version suivante change l'énoncé et les compétences.
select set_config('request.jwt.claim.sub','c3000000-0000-4000-8000-000000000005',true);
select set_config('request.jwt.claims','{"sub":"c3000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
select public.import_quiz(jsonb_set(jsonb_set(current_setting('reviseo.progress_quiz')::jsonb || '{"version":2}',
  '{questions,0,prompt}','"Nouvel énoncé"'),'{questions,0,skills}','["nouvelle-notion","commun"]'));

select set_config('request.jwt.claim.sub','c3000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"c3000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
select public.submit_quiz('c3000000-0000-4000-8000-000000000011','test-suivi-v07',2,'{"q1":true,"q2":"2"}');

select set_config('request.jwt.claim.sub','c3000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"c3000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
select public.submit_quiz('c3000000-0000-4000-8000-000000000012','test-suivi-v07',2,'{"q1":false,"q2":"1"}');
do $$ begin
  if exists(select 1 from public.attempts where id='c3000000-0000-4000-8000-000000000010') then
    raise exception 'Échec : B lit A';
  end if;
  begin perform public.get_student_progress('c3000000-0000-4000-8000-000000000001');
    raise exception 'Échec : B consulte le suivi de A';
  exception when insufficient_privilege then null; end;
  begin perform public.get_student_attempt('c3000000-0000-4000-8000-000000000001','c3000000-0000-4000-8000-000000000010');
    raise exception 'Échec : B consulte le détail de A';
  exception when insufficient_privilege then null; end;
end $$;

select set_config('request.jwt.claim.sub','c3000000-0000-4000-8000-000000000004',true);
select set_config('request.jwt.claims','{"sub":"c3000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
do $$ begin
  begin perform public.list_students();
    raise exception 'Échec : enseignant peut lister les élèves sans périmètre';
  exception when insufficient_privilege then null; end;
  begin perform public.get_student_progress('c3000000-0000-4000-8000-000000000001');
    raise exception 'Échec : enseignant peut consulter tous les élèves';
  exception when insufficient_privilege then null; end;
  begin perform public.get_student_attempt('c3000000-0000-4000-8000-000000000001','c3000000-0000-4000-8000-000000000010');
    raise exception 'Échec : enseignant peut consulter le détail';
  exception when insufficient_privilege then null; end;
end $$;

select set_config('request.jwt.claim.sub','c3000000-0000-4000-8000-000000000005',true);
select set_config('request.jwt.claims','{"sub":"c3000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
do $$
declare
  p jsonb;
  d jsonb;
  students jsonb;
  student_a uuid := 'c3000000-0000-4000-8000-000000000001';
  student_b uuid := 'c3000000-0000-4000-8000-000000000002';
begin
  students := public.list_students();
  if not exists(select 1 from jsonb_array_elements(students) s where s->>'userId'=student_a::text)
    or exists(select 1 from jsonb_array_elements(students) s where s->>'userId' in
      ('c3000000-0000-4000-8000-000000000004','c3000000-0000-4000-8000-000000000005') or s ? 'email') then
    raise exception 'Échec : liste élèves / confidentialité';
  end if;

  p := public.get_student_progress(student_a);
  if p->>'studentId' is distinct from student_a::text or p->>'attemptCount' is distinct from '2'
    or p->>'quizCount' is distinct from '1' or p->>'correct' is distinct from '3' or p->>'total' is distinct from '4'
    or jsonb_array_length(p->'attempts')<>2 or jsonb_array_length(p->'chapters')<>1
    or p->'chapters'->0->>'correct' is distinct from '3' or p->'chapters'->0->>'total' is distinct from '4'
    or not exists(select 1 from jsonb_array_elements(p->'skills') s where s->>'skill'='ancienne-notion' and s->>'total'='1' and s->>'correct'='0')
    or not exists(select 1 from jsonb_array_elements(p->'skills') s where s->>'skill'='nouvelle-notion' and s->>'total'='1' and s->>'correct'='1')
    or not exists(select 1 from jsonb_array_elements(p->'skills') s where s->>'skill'='commun' and s->>'total'='4' and s->>'correct'='3') then
    raise exception 'Échec : agrégats ou compétences historiques incorrects';
  end if;
  p := public.get_student_progress(student_b);
  if p->>'attemptCount' is distinct from '1' or p->>'correct' is distinct from '0' or p->>'total' is distinct from '2' then
    raise exception 'Échec : résultats mélangés entre les élèves';
  end if;
  p := public.get_student_progress('c3000000-0000-4000-8000-000000000003');
  if p->>'attemptCount' is distinct from '0' or p->>'total' is distinct from '0'
    or p->'chapters' is distinct from '[]'::jsonb or p->'skills' is distinct from '[]'::jsonb or p->'attempts' is distinct from '[]'::jsonb then
    raise exception 'Échec : résultat élève sans tentative';
  end if;
  d := public.get_student_attempt(student_a,'c3000000-0000-4000-8000-000000000010');
  if d->'result'->>'score' is distinct from '1' or d->'result'->>'quizVersion' is distinct from '1'
    or d->'questions'->0->>'prompt' is distinct from 'Ancien énoncé'
    or d->'result'->'answers'->0->'selectedAnswer' is distinct from 'false'::jsonb
    or d->'result'->'answers'->0->'correctAnswer' is distinct from 'true'::jsonb
    or d->'result'->'answers'->0->>'explanation' is distinct from 'Explication 1' then
    raise exception 'Échec : ancien énoncé ou correction non conservés';
  end if;
  begin perform public.get_student_attempt(student_b,'c3000000-0000-4000-8000-000000000010');
    raise exception 'Échec : tentative d’un autre élève acceptée';
  exception when sqlstate '22023' then null; end;
  begin perform public.get_student_progress('c3000000-0000-4000-8000-000000000004');
    raise exception 'Échec : non-élève accepté';
  exception when sqlstate '22023' then null; end;
  begin perform * from reviseo_private.answer_keys;
    raise exception 'Échec : corrigés privés accessibles directement';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
select 'OK — suivi admin, séparation des élèves, statistiques, versions et corrections historiques' as result;
rollback;
