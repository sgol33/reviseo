-- Test de l'import v0.4. Toutes les données fictives sont annulées.
begin;
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('c1000000-0000-4000-8000-000000000001','authenticated','authenticated','reviseo-import-student@example.invalid','{}'),
 ('c1000000-0000-4000-8000-000000000002','authenticated','authenticated','reviseo-import-teacher@example.invalid','{}'),
 ('c1000000-0000-4000-8000-000000000003','authenticated','authenticated','reviseo-import-admin@example.invalid','{}');
update public.profiles set role='teacher' where user_id='c1000000-0000-4000-8000-000000000002';
update public.profiles set role='admin' where user_id='c1000000-0000-4000-8000-000000000003';
select set_config('reviseo.test_import', '{"schemaVersion":1,"id":"test-import-v04","version":1,"title":"Test temporaire","educationLevel":"Seconde","subject":"Mathématiques (test)","chapter":"Import temporaire","difficulty":1,"questions":[{"id":"q1","type":"single_choice","prompt":"2 + 3 = ?","options":[{"id":"a","text":"5"},{"id":"b","text":"8"}],"answer":"a","explanation":"2 + 3 = 5.","skills":["addition"]}]}',true);

set local role anon;
do $$ begin
  begin perform public.import_quiz(current_setting('reviseo.test_import')::jsonb);
    raise exception 'Échec : import anonyme autorisé';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','c1000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$ begin
  begin perform public.import_quiz(current_setting('reviseo.test_import')::jsonb);
    raise exception 'Échec : import élève autorisé';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub','c1000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$ begin
  begin perform public.import_quiz(current_setting('reviseo.test_import')::jsonb);
    raise exception 'Échec : import enseignant autorisé';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub','c1000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$
declare
  j jsonb := current_setting('reviseo.test_import')::jsonb;
  bad jsonb;
  res jsonb;
begin
  for bad in select unnest(array[
    j || '{"schemaVersion":2}', j || '{"version":0}', j || '{"difficulty":2.5}',
    j || '{"unknown":"x"}', j || '{"questions":[]}', j || '{"questions":"abc"}',
    j || '{"title":"   "}', j || '{"id":"BAD ID"}',
    jsonb_set(j,'{questions,0,type}','"numeric"'),
    jsonb_set(j,'{questions,0,answer}','"unknown"'),
    jsonb_set(j,'{questions,0,options,1,id}','"a"'),
    jsonb_set(j,'{questions,0,skills}','["addition","addition"]'),
    jsonb_set(j,'{questions,0}','{}'),
    jsonb_set(j,'{questions}',(j->'questions') || (j->'questions')),
    j || jsonb_build_object('description',repeat('x',1048576))
  ]) loop
    begin perform public.import_quiz(bad);
      raise exception 'Échec : quiz invalide accepté';
    exception when sqlstate '22023' then null; end;
  end loop;
  res := public.import_quiz(j);
  if res is distinct from '{"id":"test-import-v04","version":1,"questionCount":1}'::jsonb then
    raise exception 'Échec : import valide non confirmé';
  end if;
  begin perform public.import_quiz(j);
    raise exception 'Échec : écrasement de version autorisé';
  exception when sqlstate '22023' then null; end;
  begin perform public.import_quiz(j || '{"version":3}');
    raise exception 'Échec : saut de version autorisé';
  exception when sqlstate '22023' then null; end;
  begin perform public.import_quiz(j || '{"version":2,"chapter":"Chapitre distinct"}');
    raise exception 'Échec : changement implicite de chapitre autorisé';
  exception when sqlstate '22023' then null; end;
end $$;

-- L'élève retrouve seulement le contenu public et peut le corriger.
select set_config('request.jwt.claim.sub','c1000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$
declare q jsonb; r jsonb;
begin
  q := public.get_quiz('test-import-v04',1);
  if q is null or q->'questions'->0 ? 'answer' or q->'questions'->0 ? 'explanation' then
    raise exception 'Échec : le quiz importé divulgue son corrigé ou est inaccessible';
  end if;
  r := public.submit_quiz('c1000000-0000-4000-8000-000000000010','test-import-v04',1,'{"q1":"a"}');
  if r->>'score' is distinct from '1' then raise exception 'Échec : correction importée incorrecte'; end if;
end $$;
select set_config('request.jwt.claim.sub','c1000000-0000-4000-8000-000000000003',true);
select set_config('request.jwt.claims','{"sub":"c1000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
do $$
declare j jsonb := current_setting('reviseo.test_import')::jsonb; r jsonb;
begin
  r := public.import_quiz(j || '{"version":2,"educationLevel":" seconde ","subject":"mathématiques (test)"}');
  if r->>'version' is distinct from '2' then raise exception 'Échec : version suivante non publiée'; end if;
  if public.get_quiz('test-import-v04',1) is not null or public.get_quiz('test-import-v04',2) is null then
    raise exception 'Échec : version publique incorrecte';
  end if;
  if not exists (select 1 from public.attempts where id='c1000000-0000-4000-8000-000000000010' and quiz_version=1 and score=1) then
    raise exception 'Échec : ancien résultat non conservé';
  end if;
end $$;
reset role;
do $$ begin
  if (select count(*) from public.quiz_versions where quiz_id='test-import-v04') <> 2 then raise exception 'Échec : versions non conservées'; end if;
  if (select count(*) from public.subjects where lower(label)='mathématiques (test)') <> 1 then raise exception 'Échec : matière dupliquée'; end if;
  if (select count(*) from public.chapters where label='Chapitre distinct') <> 0 then raise exception 'Échec : taxonomie orpheline'; end if;
  if (select count(*) from reviseo_private.answer_keys where quiz_id='test-import-v04') <> 2 then raise exception 'Échec : corrigés non conservés'; end if;
end $$;
select 'OK — import, droits, validation, versionnement et correction testés' as result;
rollback;
