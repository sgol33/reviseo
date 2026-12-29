-- v0.5 : vérification transactionnelle des types et de la compatibilité.
begin;
insert into auth.users(id,aud,role,email,raw_user_meta_data) values
 ('c2000000-0000-4000-8000-000000000001','authenticated','authenticated','reviseo-types-student@example.invalid','{}'),
 ('c2000000-0000-4000-8000-000000000002','authenticated','authenticated','reviseo-types-admin@example.invalid','{}');
update public.profiles set role='admin' where user_id='c2000000-0000-4000-8000-000000000002';
select set_config('reviseo.test_types',$quiz$
{"schemaVersion":2,"id":"test-questions-mixtes","version":1,"title":"Questions mixtes (test)","educationLevel":"Seconde","subject":"Mathématiques (test)","chapter":"Calcul numérique (test)","difficulty":1,"questions":[
{"id":"q1","type":"single_choice","prompt":"2 + 3 = ?","options":[{"id":"a","text":"5"},{"id":"b","text":"6"}],"answer":"a","explanation":"2 + 3 = 5.","skills":["calcul"]},
{"id":"q2","type":"multiple_choice","prompt":"Quels nombres sont pairs ?","options":[{"id":"a","text":"2"},{"id":"b","text":"3"},{"id":"c","text":"4"}],"answer":["a","c"],"explanation":"2 et 4 sont des multiples de 2.","skills":["parite"]},
{"id":"q3","type":"true_false","prompt":"7 est un nombre pair.","answer":false,"explanation":"7 est impair.","skills":["parite"]},
{"id":"q4","type":"numeric","prompt":"Donner 0,2 à 0,1 près.","answer":0.2,"tolerance":0.1,"explanation":"Écart inférieur ou égal à 0,1.","skills":["approximation"]},
{"id":"q5","type":"numeric","prompt":"Convertis 0,5 A en milliampères.","answer":500,"unit":"mA","explanation":"1 A = 1000 mA.","skills":["conversion"]}]}
$quiz$,true);
set local role anon;
do $$ begin
  begin perform public.get_catalog_v2(); raise exception 'Échec : catalogue v2 visible anonymement';
  exception when insufficient_privilege then null; end;
  begin perform public.get_quiz_v2('test-questions-mixtes',1); raise exception 'Échec : quiz v2 visible anonymement';
  exception when insufficient_privilege then null; end;
end $$;
reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub','c2000000-0000-4000-8000-000000000002',true);
select set_config('request.jwt.claims','{"sub":"c2000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
do $$
declare j jsonb := current_setting('reviseo.test_types')::jsonb; bad jsonb; res jsonb;
begin
  for bad in select unnest(array[
    j || '{"schemaVersion":1}', jsonb_set(j,'{questions,1,answer}','["a","a"]'),
    jsonb_set(j,'{questions,1,answer}','["a","intrus"]'), jsonb_set(j,'{questions,1,answer}','[]'),
    jsonb_set(j,'{questions,2,answer}','"false"'), jsonb_set(j,'{questions,3,answer}','"0.2"'),
    jsonb_set(j,'{questions,3,tolerance}','-0.1'), jsonb_set(j,'{questions,3,tolerance}','1e-101'),
    jsonb_set(j,'{questions,3,answer}','1e101'), jsonb_set(j,'{questions,4,unit}','null')
  ]) loop
    begin perform public.import_quiz(bad); raise exception 'Échec : quiz v2 invalide accepté';
    exception when sqlstate '22023' then null; end;
  end loop;
  res := public.import_quiz(j);
  if res->>'questionCount' is distinct from '5' then raise exception 'Échec : import v2 non confirmé'; end if;
end $$;
select set_config('request.jwt.claim.sub','c2000000-0000-4000-8000-000000000001',true);
select set_config('request.jwt.claims','{"sub":"c2000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
do $$
declare q jsonb; r jsonb; again jsonb; bad jsonb; payload jsonb := '{"q1":"a","q2":["c","a"],"q3":false,"q4":"0,3","q5":"5e2"}';
begin
  if public.get_quiz('test-questions-mixtes',1) is not null or exists(select 1 from jsonb_array_elements(public.get_catalog()) i where i->>'id'='test-questions-mixtes') then
    raise exception 'Échec : ancien client reçoit un quiz v2'; end if;
  q:=public.get_quiz_v2('test-questions-mixtes',1);
  if q is null or q->>'schemaVersion' is distinct from '2' or jsonb_array_length(q->'questions')<>5 then raise exception 'Échec : quiz v2 non chargé'; end if;
  if exists(select 1 from jsonb_array_elements(q->'questions') i where i ? 'answer' or i ? 'explanation' or i ? 'tolerance') then raise exception 'Échec : corrigés divulgués'; end if;
  if q->'questions'->4->>'unit' is distinct from 'mA' then raise exception 'Échec : unité publique absente'; end if;
  begin perform public.import_quiz(current_setting('reviseo.test_types')::jsonb || '{"version":2}'); raise exception 'Échec : import élève autorisé';
  exception when insufficient_privilege then null; end;
  for bad in select unnest(array[
    payload || '{"q2":[]}', payload || '{"q2":["a","a"]}', payload || '{"q2":["intrus"]}',
    payload || '{"q3":"false"}', payload || '{"q4":0.3}', payload || '{"q4":"1e999"}',
    payload || '{"q4":"0,3 V"}', payload || '{"q5":"Infinity"}', payload || '{"q5":"1e-101"}'
  ]) loop
    begin perform public.submit_quiz('c2000000-0000-4000-8000-000000000010','test-questions-mixtes',1,bad);
      raise exception 'Échec : réponse mal formée acceptée';
    exception when sqlstate '22023' then null; end;
  end loop;
  r:=public.submit_quiz('c2000000-0000-4000-8000-000000000010','test-questions-mixtes',1,payload);
  if r->>'score' is distinct from '5' or r->'answers'->0->>'correctOptionId' is distinct from 'a'
     or r->'answers'->2->'correctAnswer' is distinct from 'false'::jsonb
     or r->'answers'->3->'tolerance' is distinct from '0.1'::jsonb then raise exception 'Échec : score ou corrigé v2 incorrect'; end if;
  again:=public.submit_quiz('c2000000-0000-4000-8000-000000000010','test-questions-mixtes',1,payload);
  if again is distinct from r then raise exception 'Échec : idempotence v2'; end if;
  r:=public.submit_quiz('c2000000-0000-4000-8000-000000000011','test-questions-mixtes',1,
    '{"q1":"a","q2":["a"],"q3":true,"q4":"0.300000000000001","q5":"500.1"}');
  if r->>'score' is distinct from '1' then raise exception 'Échec : crédit partiel ou tolérance incorrecte'; end if;
  r:=public.submit_quiz('c2000000-0000-4000-8000-000000000012','test-questions-mixtes',1,
    '{"q1":"a","q2":["a","b","c"],"q3":false,"q4":"0,1","q5":"+500.0"}');
  if r->>'score' is distinct from '4' then raise exception 'Échec : choix surnuméraire ou borne basse incorrecte'; end if;
end $$;
reset role;
select 'OK — types v2, compatibilité v1, corrigés privés, exactitude numérique et idempotence' as result;
rollback;
