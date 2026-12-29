-- Réviséo v0.4 — import JSON réservé à l'administrateur.
-- La validation serveur est indépendante de la validation Ajv du navigateur.
begin;

create function reviseo_private.valid_object(p_value jsonb, p_required text[], p_optional text[] default '{}')
returns boolean language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(p_value) = 'object' then
    p_value ?& p_required and not exists (
      select 1 from jsonb_object_keys(p_value) k where not (k = any(p_required || p_optional))
    ) else false end;
$$;
create function reviseo_private.valid_text(p_value jsonb)
returns boolean language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(p_value)='string' and length(p_value #>> '{}') between 1 and 4000
    and (p_value #>> '{}') ~ '[^[:space:]]', false);
$$;
create function reviseo_private.valid_id(p_value jsonb)
returns boolean language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(p_value)='string' and (p_value #>> '{}') ~ '^[a-z0-9][a-z0-9_-]{0,79}$', false);
$$;
create function reviseo_private.valid_integer(p_value jsonb, p_min integer, p_max integer)
returns boolean language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(p_value)='number' then
    (p_value #>> '{}')::numeric between p_min and p_max
    and trunc((p_value #>> '{}')::numeric) = (p_value #>> '{}')::numeric
    else false end;
$$;
create function reviseo_private.valid_array(p_value jsonb, p_min integer, p_max integer)
returns boolean language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(p_value)='array' then jsonb_array_length(p_value) between p_min and p_max else false end;
$$;
create function reviseo_private.clean_label(p_label text)
returns text language sql immutable set search_path = '' as $$
  select regexp_replace(p_label, '^[[:space:]]+|[[:space:]]+$', '', 'g');
$$;
revoke all on function reviseo_private.valid_object(jsonb,text[],text[]), reviseo_private.valid_text(jsonb),
  reviseo_private.valid_id(jsonb), reviseo_private.valid_integer(jsonb,integer,integer),
  reviseo_private.valid_array(jsonb,integer,integer), reviseo_private.clean_label(text)
  from public, anon, authenticated;

create function reviseo_private.import_quiz(p_quiz jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_q jsonb;
  v_o jsonb;
  v_skill jsonb;
  v_id text;
  v_version integer;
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
    or not reviseo_private.valid_integer(p_quiz->'schemaVersion',1,1)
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
  for v_q in select value from jsonb_array_elements(p_quiz->'questions') loop
    v_position := v_position + 1;
    if not reviseo_private.valid_object(v_q, array['id','type','prompt','options','answer','explanation','skills'])
      or not reviseo_private.valid_id(v_q->'id')
      or (v_q->'type') is distinct from '"single_choice"'::jsonb
      or not reviseo_private.valid_text(v_q->'prompt')
      or not reviseo_private.valid_text(v_q->'explanation')
      or not reviseo_private.valid_id(v_q->'answer')
      or not reviseo_private.valid_array(v_q->'options',2,8)
      or not reviseo_private.valid_array(v_q->'skills',1,20) then
      raise exception 'INVALID_QUIZ: question % invalide', v_position using errcode = '22023';
    end if;
    if v_q->>'id' = any(v_questions) then
      raise exception 'INVALID_QUIZ: identifiant de question en double' using errcode = '22023';
    end if;
    v_questions := array_append(v_questions, v_q->>'id');
    v_options := '{}';
    for v_o in select value from jsonb_array_elements(v_q->'options') loop
      if not reviseo_private.valid_object(v_o,array['id','text'])
        or not reviseo_private.valid_id(v_o->'id')
        or not reviseo_private.valid_text(v_o->'text')
        or v_o->>'id' = any(v_options) then
        raise exception 'INVALID_QUIZ: proposition invalide ou en double (question %)', v_position using errcode = '22023';
      end if;
      v_options := array_append(v_options,v_o->>'id');
    end loop;
    if not (v_q->>'answer' = any(v_options)) then
      raise exception 'INVALID_QUIZ: réponse inconnue (question %)', v_position using errcode = '22023';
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
  insert into public.quiz_versions(quiz_id,version,title,description,difficulty)
    values(v_id,v_version,p_quiz->>'title',p_quiz->>'description',(p_quiz->>'difficulty')::numeric::integer);
  v_position := 0;
  for v_q in select value from jsonb_array_elements(p_quiz->'questions') loop
    v_position := v_position + 1;
    insert into public.questions(quiz_id,quiz_version,question_id,position,type,prompt,options,skills)
      values(v_id,v_version,v_q->>'id',v_position,'single_choice',v_q->>'prompt',v_q->'options',
        array(select jsonb_array_elements_text(v_q->'skills')));
    insert into reviseo_private.answer_keys(quiz_id,quiz_version,question_id,correct_option_id,explanation)
      values(v_id,v_version,v_q->>'id',v_q->>'answer',v_q->>'explanation');
  end loop;
  -- Publication atomique en fin d'import ; les versions précédentes et
  -- leurs tentatives restent intactes.
  update public.quizzes set published_version=v_version where id=v_id;
  return jsonb_build_object('id',v_id,'version',v_version,'questionCount',v_position);
end;
$$;
revoke all on function reviseo_private.import_quiz(jsonb) from public, anon, authenticated;
grant execute on function reviseo_private.import_quiz(jsonb) to authenticated;

create function public.import_quiz(p_quiz jsonb)
returns jsonb language sql volatile security invoker set search_path = '' as $$
  select reviseo_private.import_quiz(p_quiz);
$$;
revoke all on function public.import_quiz(jsonb) from public, anon, authenticated;
grant execute on function public.import_quiz(jsonb) to authenticated;
commit;
