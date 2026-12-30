-- Réviséo v0.7 — suivi administratif, en lecture seule.
-- Les politiques RLS existantes ne changent pas. Les fonctions privilégiées
-- vérifient le rôle pour lire exclusivement les tentatives de l'élève demandé,
-- y compris les énoncés des versions historiques déjà réalisées.
begin;

create function public.list_students()
returns jsonb language plpgsql stable security invoker set search_path = '' as $$
begin
  if not reviseo_private.is_admin() then
    raise exception 'ADMIN_REQUIRED' using errcode='42501';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object(
      'userId',p.user_id,'displayName',p.display_name
    ) order by p.display_name,p.user_id),'[]'::jsonb)
    from public.profiles p where p.role='student');
end;
$$;

create function reviseo_private.student_progress(p_student_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  if not reviseo_private.is_admin() then
    raise exception 'ADMIN_REQUIRED' using errcode='42501';
  end if;
  if not exists (select 1 from public.profiles p where p.user_id=p_student_id and p.role='student') then
    raise exception 'STUDENT_NOT_FOUND' using errcode='22023';
  end if;

  return (
    with student_attempts as materialized (
      select a.id,a.quiz_id,a.quiz_version,a.quiz_title,a.score,a.total,a.completed_at,
        c.id chapter_id,l.label education_level,s.label subject,c.label chapter
      from public.attempts a
      join public.quizzes q on q.id=a.quiz_id
      join public.chapters c on c.id=q.chapter_id
      join public.education_levels l on l.id=c.education_level_id
      join public.subjects s on s.id=c.subject_id
      where a.user_id=p_student_id
    ), recent as (
      select * from student_attempts order by completed_at desc,id desc limit 100
    ), chapter_stats as (
      select chapter_id,education_level,subject,chapter,count(*) attempt_count,
        count(distinct quiz_id) quiz_count,sum(score) correct,sum(total) total
      from student_attempts group by chapter_id,education_level,subject,chapter
    ), skill_stats as (
      select a.chapter_id,skill.label skill,count(*) total,
        count(*) filter (where r.is_correct) correct
      from student_attempts a
      join public.attempt_answers r on r.attempt_id=a.id
      join public.questions q on q.quiz_id=r.quiz_id
        and q.quiz_version=r.quiz_version and q.question_id=r.question_id
      cross join lateral unnest(q.skills) as skill(label)
      group by a.chapter_id,skill.label
    )
    select jsonb_build_object(
      'studentId',p_student_id,
      'attemptCount',(select count(*) from student_attempts),
      'quizCount',(select count(distinct quiz_id) from student_attempts),
      'correct',(select coalesce(sum(score),0) from student_attempts),
      'total',(select coalesce(sum(total),0) from student_attempts),
      'chapters',(select coalesce(jsonb_agg(jsonb_build_object(
         'chapterId',chapter_id,'educationLevel',education_level,'subject',subject,
         'chapter',chapter,'attemptCount',attempt_count,'quizCount',quiz_count,
         'correct',correct,'total',total
       ) order by education_level,subject,chapter,chapter_id),'[]'::jsonb) from chapter_stats),
      'skills',(select coalesce(jsonb_agg(jsonb_build_object(
         'chapterId',chapter_id,'skill',skill,'correct',correct,'total',total
       ) order by chapter_id,skill),'[]'::jsonb) from skill_stats),
      'attempts',(select coalesce(jsonb_agg(jsonb_build_object(
         'id',id,'quizId',quiz_id,'quizVersion',quiz_version,'title',quiz_title,
         'score',score,'total',total,'completedAt',completed_at,'chapterId',chapter_id,
         'educationLevel',education_level,'subject',subject,'chapter',chapter
       ) order by completed_at desc,id desc),'[]'::jsonb) from recent)
    )
  );
end;
$$;

create function reviseo_private.student_attempt(p_student_id uuid,p_attempt_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  v_attempt public.attempts%rowtype;
begin
  if not reviseo_private.is_admin() then
    raise exception 'ADMIN_REQUIRED' using errcode='42501';
  end if;
  select a.* into v_attempt from public.attempts a
    join public.profiles p on p.user_id=a.user_id and p.role='student'
    where a.user_id=p_student_id and a.id=p_attempt_id;
  if not found then
    raise exception 'ATTEMPT_NOT_FOUND' using errcode='22023';
  end if;

  return jsonb_build_object('studentId',p_student_id,
    'result',reviseo_private.attempt_result(v_attempt.id),
    'questions',(select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
      'id',q.question_id,'type',q.type,'prompt',q.prompt,'skills',q.skills,
      'options',case when q.type in ('single_choice','multiple_choice') then q.options else null end,
      'unit',q.unit
    )) order by q.position),'[]'::jsonb)
    from public.attempt_answers r join public.questions q
      on q.quiz_id=r.quiz_id and q.quiz_version=r.quiz_version and q.question_id=r.question_id
    where r.attempt_id=v_attempt.id)
  );
end;
$$;

create function public.get_student_progress(p_student_id uuid)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select reviseo_private.student_progress(p_student_id);
$$;
create function public.get_student_attempt(p_student_id uuid,p_attempt_id uuid)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select reviseo_private.student_attempt(p_student_id,p_attempt_id);
$$;

revoke all on function public.list_students(),public.get_student_progress(uuid),
  public.get_student_attempt(uuid,uuid),reviseo_private.student_progress(uuid),
  reviseo_private.student_attempt(uuid,uuid) from public,anon,authenticated;
grant execute on function public.list_students(),public.get_student_progress(uuid),
  public.get_student_attempt(uuid,uuid),reviseo_private.student_progress(uuid),
  reviseo_private.student_attempt(uuid,uuid) to authenticated;
commit;
