-- Réviséo v0.8 — banques de questions et tirages serveur.
begin;
alter table public.quiz_versions add column draw_count integer
  check (draw_count is null or (draw_count between 1 and 99 and schema_version=2));

-- Un seul tirage en cours par compte et quiz. Le prochain tirage remplace le
-- précédent ; les réponses des tentatives terminées restent immuables.
create table reviseo_private.pending_draws (
  attempt_id uuid primary key,
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  quiz_id text not null,
  quiz_version integer not null,
  question_ids text[] not null check (cardinality(question_ids) between 1 and 99),
  created_at timestamptz not null default now(),
  unique(user_id,quiz_id),
  foreign key(quiz_id,quiz_version) references public.quiz_versions(quiz_id,version)
);
alter table reviseo_private.pending_draws enable row level security;
revoke all on reviseo_private.pending_draws from public,anon,authenticated;

create function public.get_catalog_v3()
returns jsonb language sql stable security invoker set search_path = '' as $$
  select coalesce(jsonb_agg(
    jsonb_strip_nulls(jsonb_build_object(
      'schemaVersion', v.schema_version, 'id', q.id, 'version', v.version,
      'title', v.title, 'description', v.description, 'difficulty', v.difficulty, 'drawCount',v.draw_count,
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
-- Les anciens clients continuent de recevoir les quiz fixes uniquement.
create or replace function public.get_catalog_v2()
returns jsonb language sql stable security invoker set search_path = '' as $$
  select coalesce(jsonb_agg(q order by n),'[]'::jsonb)
  from jsonb_array_elements(public.get_catalog_v3()) with ordinality as x(q,n)
  where not q ? 'drawCount';
$$;

create function reviseo_private.quiz_bank(p_quiz_id text, p_version integer)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'schemaVersion', v.schema_version, 'id', q.id, 'version', v.version,
    'title', v.title, 'description', v.description, 'difficulty', v.difficulty, 'drawCount',v.draw_count,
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
create or replace function public.get_quiz_v2(p_quiz_id text, p_version integer)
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
  where q.id=p_quiz_id and v.version=p_version and v.draw_count is null;
$$;
-- Sélection équilibrée par première compétence. Dans une même ronde, les
-- compétences les moins réussies reçoivent plus de poids, sans choix client.
create function reviseo_private.start_quiz_draw(p_attempt_id uuid,p_quiz_id text,p_version integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_user_id uuid:=auth.uid();
  v_bank jsonb;
  v_count integer;
  v_chapter text;
  v_ids text[];
  v_previous reviseo_private.pending_draws%rowtype;
begin
  if v_user_id is null or not reviseo_private.has_profile() then raise exception 'AUTH_REQUIRED' using errcode='42501'; end if;
  if p_attempt_id is null or p_quiz_id is null or p_version is null then raise exception 'INVALID_DRAW' using errcode='22023'; end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_attempt_id::text,0));
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user_id::text||':'||p_quiz_id,1));
  if exists(select 1 from public.attempts where id=p_attempt_id) then raise exception 'ATTEMPT_ID_CONFLICT' using errcode='22023'; end if;
  v_bank:=reviseo_private.quiz_bank(p_quiz_id,p_version);
  v_count:=(v_bank->>'drawCount')::integer;
  if v_bank is null or v_count is null then raise exception 'QUIZ_NOT_AVAILABLE' using errcode='22023'; end if;
  select * into v_previous from reviseo_private.pending_draws where attempt_id=p_attempt_id;
  if found then
    if v_previous.user_id<>v_user_id or v_previous.quiz_id<>p_quiz_id or v_previous.quiz_version<>p_version
      or v_previous.created_at<now()-interval '24 hours' then raise exception 'ATTEMPT_ID_CONFLICT' using errcode='22023'; end if;
    v_ids:=v_previous.question_ids;
  else
    select chapter_id into v_chapter from public.quizzes where id=p_quiz_id;
    with stats as (
      select q.skills[1] skill, count(*) n, count(*) filter(where not r.is_correct) errors
      from public.attempts a join public.quizzes b on b.id=a.quiz_id
      join public.attempt_answers r on r.attempt_id=a.id
      join public.questions q on q.quiz_id=r.quiz_id and q.quiz_version=r.quiz_version and q.question_id=r.question_id
      where a.user_id=v_user_id and b.chapter_id=v_chapter
      group by q.skills[1]
    ), ranked as (
      select q.question_id,q.position, row_number() over(partition by q.skills[1] order by random()) round,
        pow(random(),1.0/(1+coalesce(s.errors::float/nullif(s.n,0),0))) priority
      from public.questions q left join stats s on s.skill=q.skills[1]
      where q.quiz_id=p_quiz_id and q.quiz_version=p_version
    ), picked as (select question_id,position from ranked order by round,priority desc limit v_count)
    select array_agg(question_id order by position) into v_ids from picked;
    if cardinality(v_ids) is distinct from v_count then raise exception 'QUIZ_NOT_AVAILABLE' using errcode='22023'; end if;
    insert into reviseo_private.pending_draws(attempt_id,user_id,quiz_id,quiz_version,question_ids)
      values(p_attempt_id,v_user_id,p_quiz_id,p_version,v_ids)
      on conflict(user_id,quiz_id) do update set attempt_id=excluded.attempt_id,
        quiz_version=excluded.quiz_version,question_ids=excluded.question_ids,created_at=now();
  end if;
  return jsonb_set(v_bank,'{questions}',(select jsonb_agg(q order by n)
    from jsonb_array_elements(v_bank->'questions') with ordinality as x(q,n)
    where q->>'id'=any(v_ids)));
end;
$$;
create function public.start_quiz_draw(p_attempt_id uuid,p_quiz_id text,p_version integer)
returns jsonb language sql security invoker set search_path = '' as $$
  select reviseo_private.start_quiz_draw(p_attempt_id,p_quiz_id,p_version);
$$;
revoke all on function public.get_catalog_v3(), public.start_quiz_draw(uuid,text,integer),
  reviseo_private.start_quiz_draw(uuid,text,integer),reviseo_private.quiz_bank(text,integer) from public,anon,authenticated;
grant execute on function public.get_catalog_v3(),public.start_quiz_draw(uuid,text,integer),
  reviseo_private.start_quiz_draw(uuid,text,integer) to authenticated;

create or replace function reviseo_private.submit_quiz(p_attempt_id uuid,p_quiz_id text,p_version integer,p_answers jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_user_id uuid := auth.uid();
  v_existing public.attempts%rowtype;
  v_title text;
  v_total integer;
  v_draw_count integer;
  v_draw_ids text[];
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
  select v.title,v.draw_count into v_title,v_draw_count from public.quizzes q join public.quiz_versions v on v.quiz_id=q.id and v.version=q.published_version
    where q.id=p_quiz_id and v.version=p_version;
  if not found then raise exception 'QUIZ_NOT_AVAILABLE' using errcode='22023'; end if;
  select count(*) into v_total from public.questions where quiz_id=p_quiz_id and quiz_version=p_version;
  if v_draw_count is not null then
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_user_id::text||':'||p_quiz_id,1));
    select question_ids into v_draw_ids from reviseo_private.pending_draws
      where attempt_id=p_attempt_id and user_id=v_user_id and quiz_id=p_quiz_id and quiz_version=p_version
        and created_at >= now()-interval '24 hours';
    if not found or cardinality(v_draw_ids)<>v_draw_count then
      raise exception 'DRAW_REQUIRED' using errcode='22023'; end if;
    v_total := v_draw_count;
  elsif exists(select 1 from reviseo_private.pending_draws where attempt_id=p_attempt_id) then
    raise exception 'ATTEMPT_ID_CONFLICT' using errcode='22023';
  end if;
  if v_total<1 or v_total>100 or (select count(*) from jsonb_object_keys(p_answers))<>v_total then
    raise exception 'INVALID_ANSWERS' using errcode='22023'; end if;

  for v_q in select q.question_id,q.type,q.options,k.correct_answer,k.numeric_tolerance,k.explanation
    from public.questions q left join reviseo_private.answer_keys k on k.quiz_id=q.quiz_id and k.quiz_version=q.quiz_version and k.question_id=q.question_id
    where q.quiz_id=p_quiz_id and q.quiz_version=p_version
      and (v_draw_ids is null or q.question_id=any(v_draw_ids)) order by q.position loop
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
  if v_draw_count is not null then
    delete from reviseo_private.pending_draws where attempt_id=p_attempt_id and user_id=v_user_id;
  end if;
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
  v_draw_count integer;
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
      array['description','drawCount'])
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
  if p_quiz ? 'drawCount' then
    if v_schema<>2 or not reviseo_private.valid_integer(p_quiz->'drawCount',1,jsonb_array_length(p_quiz->'questions')-1) then
      raise exception 'INVALID_QUIZ: tirage invalide (format 2, strictement moins que la banque)' using errcode='22023'; end if;
    v_draw_count := (p_quiz->>'drawCount')::numeric::integer;
  end if;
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
  insert into public.quiz_versions(quiz_id,version,title,description,difficulty,schema_version,draw_count)
    values(v_id,v_version,p_quiz->>'title',p_quiz->>'description',(p_quiz->>'difficulty')::numeric::integer,v_schema,v_draw_count);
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

commit;
