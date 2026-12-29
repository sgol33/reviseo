-- Exécuter après les deux migrations sur un projet de développement.
-- Aucun compte ni résultat de test ne subsiste : transaction annulée.
begin;
insert into auth.users(id,aud,role,email,raw_user_meta_data)
values
 ('c0000000-0000-4000-8000-000000000001','authenticated','authenticated','reviseo-test-a@example.invalid','{"role":"admin"}'),
 ('c0000000-0000-4000-8000-000000000002','authenticated','authenticated','reviseo-test-b@example.invalid','{}'),
 ('c0000000-0000-4000-8000-000000000003','authenticated','authenticated','reviseo-test-admin@example.invalid','{}');
update public.profiles set role='admin' where user_id='c0000000-0000-4000-8000-000000000003';

-- Session anonyme : pas de catalogue ni accès direct.
set local role anon;
select set_config('request.jwt.claim.sub','',true);
select set_config('request.jwt.claims','{"role":"anon"}',true);
do $$
begin
  begin
    perform public.get_catalog();
    raise exception 'Échec : catalogue accessible anonymement';
  exception when insufficient_privilege then null; end;
  begin
    perform * from public.profiles;
    raise exception 'Échec : profils accessibles anonymement';
  exception when insufficient_privilege then null; end;
end;
$$;
reset role;

-- Élève A : le rôle fourni par les métadonnées n'est pas accepté.
set local role authenticated;
select set_config('request.jwt.claim.sub','c0000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"c0000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$
declare
  quiz jsonb;
  result jsonb;
  agn jsonb;
  payload jsonb := '{"q1":"a","q2":"a","q3":"b","q4":"d","q5":"a","q6":"c","q7":"b","q8":"d"}';
begin
  if (select count(*) from public.profiles) <> 1 or
      (select role from public.profiles) <> 'student' then
    raise exception 'Échec : profil ou rôle A';
  end if;
  begin
    update public.profiles set role='admin' where user_id=auth.uid();
    raise exception 'Échec : promotion de rôle autorisée';
  exception when insufficient_privilege then null; end;
  if jsonb_array_length(public.get_catalog()) < 2 then
    raise exception 'Échec : catalogue non accessible à A';
  end if;
  quiz := public.get_quiz('seconde-physique-electricite-01',1);
  if quiz is null or jsonb_array_length(quiz->'questions') <> 8 then
    raise exception 'Échec : quiz incomplet';
  end if;
  if exists (select 1 from jsonb_array_elements(quiz->'questions') q
      where q ? 'answer' or q ? 'explanation' or q ? 'correctOptionId') then
    raise exception 'Échec : corrigé transmis avant tentative';
  end if;
  begin
    perform * from reviseo_private.answer_keys;
    raise exception 'Échec : corrigés privés lisibles';
  exception when insufficient_privilege then null; end;
  begin
    perform reviseo_private.attempt_result('c0000000-0000-4000-8000-000000000010');
    raise exception 'Échec : fonction interne accessible';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.attempts(id,user_id,quiz_id,quiz_version,quiz_title,score,total)
    values ('c0000000-0000-4000-8000-000000000010',auth.uid(),
            'seconde-physique-electricite-01',1,'Falsification',8,8);
    raise exception 'Échec : insertion directe de score autorisée';
  exception when insufficient_privilege then null; end;

  begin
    perform public.submit_quiz('c0000000-0000-4000-8000-000000000011',
      'seconde-physique-electricite-01',1,'{"q1":"a"}');
    raise exception 'Échec : tentative incomplète acceptée';
  exception when sqlstate '22023' then null; end;

  begin
    perform public.submit_quiz('c0000000-0000-4000-8000-000000000012',
      'seconde-physique-electricite-01',1,payload || '{"q1":"inconnue"}');
    raise exception 'Échec : proposition inconnue acceptée';
  exception when sqlstate '22023' then null; end;

  result := public.submit_quiz('c0000000-0000-4000-8000-000000000010',
      'seconde-physique-electricite-01',1,payload);
  if result is null or (result->>'score')::integer <> 7 or
      (result->>'total')::integer <> 8 or jsonb_array_length(result->'answers') <> 8 or
      (result->'answers'->0->>'isCorrect')::boolean is distinct from false or
      result->'answers'->0->>'explanation' is null then
    raise exception 'Échec : note ou correction calculée incorrectement';
  end if;
  agn := public.submit_quiz('c0000000-0000-4000-8000-000000000010',
      'seconde-physique-electricite-01',1,payload);
  if result is distinct from agn or
      (select count(*) from public.attempts where id='c0000000-0000-4000-8000-000000000010') <> 1 or
      (select count(*) from public.attempt_answers where attempt_id='c0000000-0000-4000-8000-000000000010') <> 8 then
    raise exception 'Échec : doublon ou historique manquant';
  end if;
  begin
    perform public.submit_quiz('c0000000-0000-4000-8000-000000000010',
      'seconde-physique-electricite-01',1,payload || '{"q1":"c"}');
    raise exception 'Échec : modification d’une tentative déjà enregistrée';
  exception when sqlstate '22023' then null; end;
end;
$$;

-- Élève B : aucune lecture du profil ou des tentatives de A.
select set_config('request.jwt.claim.sub','c0000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"c0000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$
begin
  if exists (select 1 from public.profiles where user_id='c0000000-0000-4000-8000-000000000001')
     or exists (select 1 from public.attempts where id='c0000000-0000-4000-8000-000000000010')
     or exists (select 1 from public.attempt_answers where attempt_id='c0000000-0000-4000-8000-000000000010') then
    raise exception 'Échec : l’élève B voit des données de A';
  end if;
  begin
    perform public.submit_quiz('c0000000-0000-4000-8000-000000000010',
      'seconde-physique-electricite-01',1,'{"q1":"a","q2":"a","q3":"b","q4":"d","q5":"a","q6":"c","q7":"b","q8":"d"}');
    raise exception 'Échec : B peut accéder à la tentative de A via RPC';
  exception when sqlstate '22023' then null; end;
end;
$$;

-- Administrateur : lecture des résultats, mais pas de modification directe.
select set_config('request.jwt.claim.sub','c0000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"c0000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$
begin
  if not exists (select 1 from public.attempts where id='c0000000-0000-4000-8000-000000000010') then
    raise exception 'Échec : accès administrateur attendu';
  end if;
  begin
    update public.attempts set score=8 where id='c0000000-0000-4000-8000-000000000010';
    raise exception 'Échec : modification directe de score autorisée';
  exception when insufficient_privilege then null; end;
end;
$$;
reset role;
select 'OK — RLS, corrigés privés, score, idempotence et isolation testés' as result;
rollback;
