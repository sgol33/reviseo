-- Réviséo v0.5 — types v2, compatibilité avec les clients et les résultats v1.
begin;

alter table public.quiz_versions add column schema_version integer not null default 1 check (schema_version in (1,2));
alter table public.questions drop constraint questions_type_check, drop constraint questions_options_check;
alter table public.questions add column unit text;
alter table public.questions add constraint questions_type_check check (type in ('single_choice','multiple_choice','true_false','numeric')),
  add constraint questions_options_check check (jsonb_typeof(options)='array' and
    case when type in ('single_choice','multiple_choice') then jsonb_array_length(options) between 2 and 8
      else jsonb_array_length(options)=0 end),
  add constraint questions_unit_check check (unit is null or (type='numeric' and length(unit) between 1 and 40));

-- Convertir les réponses historiques textuelles en JSONB sans les modifier.
alter table reviseo_private.answer_keys rename column correct_option_id to correct_answer;
alter table reviseo_private.answer_keys alter column correct_answer type jsonb using to_jsonb(correct_answer);
alter table reviseo_private.answer_keys add column numeric_tolerance numeric;
alter table reviseo_private.answer_keys add constraint answer_keys_type_check check (jsonb_typeof(correct_answer) in ('string','array','boolean','number')),
  add constraint answer_keys_tolerance_check check (numeric_tolerance is null or (numeric_tolerance between 0 and 1e100 and jsonb_typeof(correct_answer)='number'));
alter table public.attempt_answers rename column selected_option_id to selected_answer;
alter table public.attempt_answers rename column correct_option_id to correct_answer;
alter table public.attempt_answers alter column selected_answer type jsonb using to_jsonb(selected_answer),
  alter column correct_answer type jsonb using to_jsonb(correct_answer);
alter table public.attempt_answers add column numeric_tolerance numeric;

create function reviseo_private.valid_numeric_value(p_value jsonb)
returns boolean language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(p_value)='number' then
    abs((p_value #>> '{}')::numeric) <= 1e100 and
    ((p_value #>> '{}')::numeric = 0 or abs((p_value #>> '{}')::numeric) >= 1e-100)
  else false end;
$$;
create function reviseo_private.parse_numeric_response(p_value jsonb)
returns numeric language plpgsql immutable set search_path = '' as $$
declare t text; v numeric;
begin
  if jsonb_typeof(p_value) is distinct from 'string' then return null; end if;
  t := p_value #>> '{}';
  if length(t)>64 then return null; end if;
  t := replace(reviseo_private.clean_label(t),',','.');
  if t !~ '^[+-]?([0-9]+(\.[0-9]*)?|\.[0-9]+)([eE][+-]?[0-9]{1,3})?$' then return null; end if;
  v := t::numeric;
  if abs(v)>1e100 or (v<>0 and abs(v)<1e-100) then return null; end if;
  return v;
end;
$$;
create function reviseo_private.valid_response(p_type text,p_value jsonb,p_options jsonb)
returns boolean language plpgsql immutable set search_path = '' as $$
begin
  case p_type
    when 'single_choice' then return reviseo_private.valid_id(p_value) and exists (
      select 1 from jsonb_array_elements(p_options) o where o->>'id'=p_value #>> '{}');
    when 'multiple_choice' then
      if not reviseo_private.valid_array(p_value,1,8) then return false; end if;
      return (select count(distinct value)=count(*) from jsonb_array_elements(p_value)) and not exists (
        select 1 from jsonb_array_elements(p_value) a where not reviseo_private.valid_id(a)
          or not exists (select 1 from jsonb_array_elements(p_options) o where o->>'id'=a #>> '{}'));
    when 'true_false' then return coalesce(jsonb_typeof(p_value)='boolean',false);
    when 'numeric' then return reviseo_private.parse_numeric_response(p_value) is not null;
    else return false;
  end case;
end;
$$;
revoke all on function reviseo_private.valid_numeric_value(jsonb), reviseo_private.parse_numeric_response(jsonb),
  reviseo_private.valid_response(text,jsonb,jsonb) from public, anon, authenticated;

-- Nouveau contrat de lecture. Les anciens clients ne retrouvent que les quiz v1.
create function public.get_catalog_v2()
returns jsonb language sql stable security invoker set search_path = '' as $$
  select coalesce(jsonb_agg(
    jsonb_strip_nulls(jsonb_build_object(
      'schemaVersion', v.schema_version, 'id', q.id, 'version', v.version,
      'title', v.title, 'description', v.description, 'difficulty', v.difficulty,
      'educationLevel', l.label, 'subject', s.label, 'chapter', c.label,
      'questionCount', (select count(*) from public.questions p
        where p.quiz_id = q.id and p.quiz_version = v.version)
    )) order by l.sort_order, s.label, v.difficulty, v.title
  ), '[]'::jsonb)
  from public.quizzes q
  join public.quiz_versions v on v.quiz_id=q.id and v.version=q.published_version
  join public.chapters c on c.id=q.chapter_id
  join public.education_levels l on l.id=c.education_level_id
  join public.subjects s on s.id=c.subject_id;
$$;
create function public.get_quiz_v2(p_quiz_id text, p_version integer)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'schemaVersion', v.schema_version, 'id', q.id, 'version', v.version,
    'title', v.title, 'description', v.description, 'difficulty', v.difficulty,
    'educationLevel', l.label, 'subject', s.label, 'chapter', c.label,
    'questions', (select coalesce(jsonb_agg(
      jsonb_strip_nulls(jsonb_build_object('id', p.question_id, 'type', p.type, 'prompt', p.prompt,
        'options', case when p.type in ('single_choice','multiple_choice') then p.options else null end,
        'unit', p.unit, 'skills', p.skills)) order by p.position
    ), '[]'::jsonb) from public.questions p
       where p.quiz_id=q.id and p.quiz_version=v.version)
  ))
  from public.quizzes q
  join public.quiz_versions v on v.quiz_id=q.id and v.version=q.published_version
  join public.chapters c on c.id=q.chapter_id
  join public.education_levels l on l.id=c.education_level_id
  join public.subjects s on s.id=c.subject_id
  where q.id=p_quiz_id and v.version=p_version;
$$;
revoke all on function public.get_catalog_v2(), public.get_quiz_v2(text,integer) from public, anon, authenticated;
grant execute on function public.get_catalog_v2(), public.get_quiz_v2(text,integer) to authenticated;
create or replace function public.get_catalog()
returns jsonb language sql stable security invoker set search_path = '' as $$
  select coalesce(jsonb_agg(q order by n),'[]'::jsonb)
  from jsonb_array_elements(public.get_catalog_v2()) with ordinality as x(q,n)
  where q->>'schemaVersion'='1';
$$;
create or replace function public.get_quiz(p_quiz_id text,p_version integer)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select q from (select public.get_quiz_v2(p_quiz_id,p_version) q) x where q->>'schemaVersion'='1';
$$;

-- La réponse historique v1 garde ses deux champs historiques, en plus du
-- nouveau contrat générique utilisé pour les quatre types de question.
create or replace function reviseo_private.attempt_result(p_attempt_id uuid)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'attemptId',a.id,'quizId',a.quiz_id,'quizVersion',a.quiz_version,'score',a.score,'total',a.total,
    'percentage',round(100.0*a.score/a.total)::integer,
    'answers',(select jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'questionId',r.question_id,'selectedAnswer',r.selected_answer,'correctAnswer',r.correct_answer,
      'selectedOptionId',case when p.type='single_choice' then r.selected_answer #>> '{}' end,
      'correctOptionId',case when p.type='single_choice' then r.correct_answer #>> '{}' end,
      'tolerance',r.numeric_tolerance,'isCorrect',r.is_correct,'explanation',r.explanation
    )) order by p.position)
    from public.attempt_answers r join public.questions p on p.quiz_id=r.quiz_id
      and p.quiz_version=r.quiz_version and p.question_id=r.question_id where r.attempt_id=a.id)
  ) from public.attempts a where a.id=p_attempt_id;
$$;
create or replace function reviseo_private.submit_quiz(p_attempt_id uuid,p_quiz_id text,p_version integer,p_answers jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_user_id uuid := auth.uid();
  v_existing public.attempts%rowtype;
  v_title text;
  v_total integer;
  v_score integer := 0;
  v_saved_answers jsonb;
  v_q record;
  v_selected jsonb;
  v_correct boolean;
  v_rows jsonb := '[]'::jsonb;
begin
  if v_user_id is null or not reviseo_private.has_profile() then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
  if p_attempt_id is null or p_quiz_id is null or p_version is null or jsonb_typeof(p_answers) is distinct from 'object'
    or octet_length(p_answers::text)>1048576 then raise exception 'INVALID_ANSWERS' using errcode='22023'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_attempt_id::text,0));
  select * into v_existing from public.attempts where id=p_attempt_id;
  if found then
    if v_existing.user_id<>v_user_id or v_existing.quiz_id<>p_quiz_id or v_existing.quiz_version<>p_version then
      raise exception 'ATTEMPT_ID_CONFLICT' using errcode='22023'; end if;
    select jsonb_object_agg(question_id,selected_answer) into v_saved_answers from public.attempt_answers where attempt_id=p_attempt_id;
    if v_saved_answers is distinct from p_answers then raise exception 'ATTEMPT_ID_CONFLICT' using errcode='22023'; end if;
    return reviseo_private.attempt_result(p_attempt_id);
  end if;
  select v.title into v_title from public.quizzes q join public.quiz_versions v on v.quiz_id=q.id and v.version=q.published_version
    where q.id=p_quiz_id and v.version=p_version;
  if not found then raise exception 'QUIZ_NOT_AVAILABLE' using errcode='22023'; end if;
  select count(*) into v_total from public.questions where quiz_id=p_quiz_id and quiz_version=p_version;
  if v_total<1 or v_total>100 or (select count(*) from jsonb_object_keys(p_answers))<>v_total then
    raise exception 'INVALID_ANSWERS' using errcode='22023'; end if;

  for v_q in select q.question_id,q.type,q.options,k.correct_answer,k.numeric_tolerance,k.explanation
    from public.questions q left join reviseo_private.answer_keys k on k.quiz_id=q.quiz_id and k.quiz_version=q.quiz_version and k.question_id=q.question_id
    where q.quiz_id=p_quiz_id and q.quiz_version=p_version order by q.position loop
    v_selected := p_answers->v_q.question_id;
    if not reviseo_private.valid_response(v_q.type,v_selected,v_q.options) then raise exception 'INVALID_ANSWERS' using errcode='22023'; end if;
    if v_q.correct_answer is null then raise exception 'QUIZ_NOT_AVAILABLE' using errcode='22023'; end if;
    if v_q.type='numeric' then
      if not reviseo_private.valid_numeric_value(v_q.correct_answer) or v_q.numeric_tolerance is null
        then raise exception 'QUIZ_NOT_AVAILABLE' using errcode='22023'; end if;
      v_correct := abs(reviseo_private.parse_numeric_response(v_selected) - (v_q.correct_answer #>> '{}')::numeric) <= v_q.numeric_tolerance;
    else
      if not reviseo_private.valid_response(v_q.type,v_q.correct_answer,v_q.options) then raise exception 'QUIZ_NOT_AVAILABLE' using errcode='22023'; end if;
      v_correct := case when v_q.type='multiple_choice' then v_selected @> v_q.correct_answer and v_q.correct_answer @> v_selected
        else v_selected = v_q.correct_answer end;
    end if;
    if v_correct then v_score:=v_score+1; end if;
    v_rows := v_rows || jsonb_build_array(jsonb_build_object('question_id',v_q.question_id,'selected_answer',v_selected,
      'correct_answer',v_q.correct_answer,'numeric_tolerance',v_q.numeric_tolerance,'is_correct',v_correct,'explanation',v_q.explanation));
  end loop;
  insert into public.attempts(id,user_id,quiz_id,quiz_version,quiz_title,score,total)
    values(p_attempt_id,v_user_id,p_quiz_id,p_version,v_title,v_score,v_total);
  insert into public.attempt_answers(attempt_id,quiz_id,quiz_version,question_id,selected_answer,correct_answer,numeric_tolerance,is_correct,explanation)
    select p_attempt_id,p_quiz_id,p_version,r.question_id,r.selected_answer,r.correct_answer,r.numeric_tolerance,r.is_correct,r.explanation
    from jsonb_to_recordset(v_rows) as r(question_id text,selected_answer jsonb,correct_answer jsonb,numeric_tolerance numeric,is_correct boolean,explanation text);
  return reviseo_private.attempt_result(p_attempt_id);
end;
$$;

create or replace function reviseo_private.import_quiz(p_quiz jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_q jsonb;
  v_o jsonb;
  v_skill jsonb;
  v_id text;
  v_version integer;
  v_schema integer;
  v_type text;
  v_q_required text[];
  v_q_optional text[];
  v_level text;
  v_subject text;
  v_chapter text;
  v_level_label text;
  v_subject_label text;
  v_chapter_label text;
  v_existing_chapter text;
  v_previous integer;
  v_position integer := 0;
  v_questions text[] := '{}';
  v_options text[];
  v_skills text[];
begin
  if not reviseo_private.is_admin() then
    raise exception 'ADMIN_REQUIRED' using errcode = '42501';
  end if;
  if p_quiz is null or octet_length(p_quiz::text) > 1048576 then
    raise exception 'INVALID_QUIZ: taille maximale 1 Mio' using errcode = '22023';
  end if;
  if not reviseo_private.valid_object(p_quiz,
      array['schemaVersion','id','version','title','educationLevel','subject','chapter','difficulty','questions'],
      array['description'])
    or not reviseo_private.valid_integer(p_quiz->'schemaVersion',1,2)
    or not reviseo_private.valid_id(p_quiz->'id')
    or not reviseo_private.valid_integer(p_quiz->'version',1,2147483647)
    or not reviseo_private.valid_integer(p_quiz->'difficulty',1,4)
    or not reviseo_private.valid_text(p_quiz->'title')
    or not reviseo_private.valid_text(p_quiz->'educationLevel')
    or not reviseo_private.valid_text(p_quiz->'subject')
    or not reviseo_private.valid_text(p_quiz->'chapter')
    or (p_quiz ? 'description' and not reviseo_private.valid_text(p_quiz->'description'))
    or not reviseo_private.valid_array(p_quiz->'questions',1,100) then
    raise exception 'INVALID_QUIZ: métadonnées ou questions invalides' using errcode = '22023';
  end if;
  v_schema := (p_quiz->>'schemaVersion')::numeric::integer;
  for v_q in select value from jsonb_array_elements(p_quiz->'questions') loop
    v_position := v_position + 1;
    v_type := v_q->>'type';
    if v_type is null or v_type not in ('single_choice','multiple_choice','true_false','numeric')
      or (v_schema=1 and v_type<>'single_choice') then
      raise exception 'INVALID_QUIZ: type de question % incompatible avec le format',v_position using errcode='22023';
    end if;
    v_q_required := array['id','type','prompt','answer','explanation','skills'];
    v_q_optional := '{}';
    if v_type in ('single_choice','multiple_choice') then v_q_required:=array_append(v_q_required,'options'); end if;
    if v_type='numeric' then v_q_optional:=array['tolerance','unit']; end if;
    if not reviseo_private.valid_object(v_q,v_q_required,v_q_optional)
      or not reviseo_private.valid_id(v_q->'id')
      or jsonb_typeof(v_q->'type') is distinct from 'string'
      or not reviseo_private.valid_text(v_q->'prompt') or not reviseo_private.valid_text(v_q->'explanation')
      or not reviseo_private.valid_array(v_q->'skills',1,20) then
      raise exception 'INVALID_QUIZ: question % invalide',v_position using errcode='22023';
    end if;
    if v_q->>'id' = any(v_questions) then
      raise exception 'INVALID_QUIZ: identifiant de question en double' using errcode = '22023';
    end if;
    v_questions := array_append(v_questions, v_q->>'id');
    if v_type in ('single_choice','multiple_choice') then
      if not reviseo_private.valid_array(v_q->'options',2,8) then
        raise exception 'INVALID_QUIZ: choix invalides (question %)',v_position using errcode='22023'; end if;
      v_options := '{}';
      for v_o in select value from jsonb_array_elements(v_q->'options') loop
        if not reviseo_private.valid_object(v_o,array['id','text'])
          or not reviseo_private.valid_id(v_o->'id') or not reviseo_private.valid_text(v_o->'text')
          or v_o->>'id'=any(v_options) then raise exception 'INVALID_QUIZ: proposition invalide ou en double (question %)',v_position using errcode='22023'; end if;
        v_options:=array_append(v_options,v_o->>'id');
      end loop;
      if not reviseo_private.valid_response(v_type,v_q->'answer',v_q->'options') then
        raise exception 'INVALID_QUIZ: réponses correctes invalides (question %)',v_position using errcode='22023'; end if;
    elsif v_type='true_false' then
      if not reviseo_private.valid_response(v_type,v_q->'answer','[]') then
        raise exception 'INVALID_QUIZ: réponse vrai/faux invalide (question %)',v_position using errcode='22023'; end if;
    else
      if not reviseo_private.valid_numeric_value(v_q->'answer') then
        raise exception 'INVALID_QUIZ: réponse numérique invalide (question %)',v_position using errcode='22023'; end if;
      if v_q ? 'tolerance' then
        if not reviseo_private.valid_numeric_value(v_q->'tolerance') then
          raise exception 'INVALID_QUIZ: tolérance invalide (question %)',v_position using errcode='22023'; end if;
        if (v_q->>'tolerance')::numeric<0 then
          raise exception 'INVALID_QUIZ: tolérance négative (question %)',v_position using errcode='22023'; end if;
      end if;
      if v_q ? 'unit' and (not reviseo_private.valid_text(v_q->'unit') or length(v_q->>'unit')>40) then
        raise exception 'INVALID_QUIZ: unité invalide (question %)',v_position using errcode='22023'; end if;
    end if;
    v_skills := '{}';
    for v_skill in select value from jsonb_array_elements(v_q->'skills') loop
      if not reviseo_private.valid_id(v_skill) or (v_skill #>> '{}') = any(v_skills) then
        raise exception 'INVALID_QUIZ: compétence invalide ou en double (question %)', v_position using errcode = '22023';
      end if;
      v_skills := array_append(v_skills,v_skill #>> '{}');
    end loop;
  end loop;

  -- Les imports sont sérialisés pour protéger versions et taxonomie contre
  -- les collisions entre deux administrateurs (aucune autre écriture client).
  perform pg_catalog.pg_advisory_xact_lock(341729883, 4);
  v_id := p_quiz->>'id';
  v_version := (p_quiz->>'version')::numeric::integer;
  select chapter_id into v_existing_chapter from public.quizzes where id=v_id;
  select coalesce(max(version),0) into v_previous from public.quiz_versions where quiz_id=v_id;
  if v_version::bigint <> v_previous::bigint + 1 then
    raise exception 'VERSION_CONFLICT: version attendue %', v_previous::bigint+1 using errcode = '22023';
  end if;

  -- Réutilisation des libellés existants, sans tenir compte de la casse et
  -- des espaces périphériques. Les nouveaux identifiants sont déterministes.
  v_level_label := reviseo_private.clean_label(p_quiz->>'educationLevel');
  v_subject_label := reviseo_private.clean_label(p_quiz->>'subject');
  v_chapter_label := reviseo_private.clean_label(p_quiz->>'chapter');
  select id into v_level from public.education_levels
    where lower(reviseo_private.clean_label(label))=lower(v_level_label) order by id limit 1;
  if v_level is null then
    v_level := 'level-' || md5(lower(v_level_label));
    insert into public.education_levels(id,label) values (v_level,v_level_label);
  end if;
  select id into v_subject from public.subjects
    where lower(reviseo_private.clean_label(label))=lower(v_subject_label) order by id limit 1;
  if v_subject is null then
    v_subject := 'subject-' || md5(lower(v_subject_label));
    insert into public.subjects(id,label) values (v_subject,v_subject_label);
  end if;
  select id into v_chapter from public.chapters where education_level_id=v_level and subject_id=v_subject
    and lower(reviseo_private.clean_label(label))=lower(v_chapter_label) order by id limit 1;
  if v_chapter is null then
    v_chapter := 'chapter-' || md5(v_level || ':' || v_subject || ':' || lower(v_chapter_label));
    insert into public.chapters(id,education_level_id,subject_id,label) values (v_chapter,v_level,v_subject,v_chapter_label);
  end if;
  if v_existing_chapter is not null and v_existing_chapter <> v_chapter then
    raise exception 'CHAPTER_CONFLICT' using errcode = '22023';
  end if;
  if v_existing_chapter is null then
    insert into public.quizzes(id,chapter_id) values (v_id,v_chapter);
  end if;
  insert into public.quiz_versions(quiz_id,version,title,description,difficulty,schema_version)
    values(v_id,v_version,p_quiz->>'title',p_quiz->>'description',(p_quiz->>'difficulty')::numeric::integer,v_schema);
  v_position := 0;
  for v_q in select value from jsonb_array_elements(p_quiz->'questions') loop
    v_position := v_position + 1;
    insert into public.questions(quiz_id,quiz_version,question_id,position,type,prompt,options,skills,unit)
      values(v_id,v_version,v_q->>'id',v_position,v_q->>'type',v_q->>'prompt',coalesce(v_q->'options','[]'::jsonb),
        array(select jsonb_array_elements_text(v_q->'skills')),v_q->>'unit');
    insert into reviseo_private.answer_keys(quiz_id,quiz_version,question_id,correct_answer,explanation,numeric_tolerance)
      values(v_id,v_version,v_q->>'id',v_q->'answer',v_q->>'explanation',
        case when v_q->>'type'='numeric' then coalesce((v_q->>'tolerance')::numeric,0) end);
  end loop;
  -- Publication atomique en fin d'import ; les versions précédentes et
  -- leurs tentatives restent intactes.
  update public.quizzes set published_version=v_version where id=v_id;
  return jsonb_build_object('id',v_id,'version',v_version,'questionCount',v_position);
end;
$$;

-- L’API import_quiz et submit_quiz existante conserve ses droits. Les fonctions
-- privées remplacées conservent leurs ACL ; les nouveaux lecteurs sont authentifiés.
commit;
