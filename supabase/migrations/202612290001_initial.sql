-- Réviséo v0.3 — comptes, catalogue et correction sécurisée.
-- À exécuter une seule fois dans un nouveau projet Supabase (rôle postgres).
begin;

create schema reviseo_private;
revoke all on schema reviseo_private from public, anon, authenticated;
grant usage on schema reviseo_private to authenticated;
alter default privileges in schema reviseo_private revoke execute on functions from public;

create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'student' check (role in ('student', 'teacher', 'admin')),
  display_name text not null default 'Élève' check (length(display_name) between 1 and 100),
  created_at timestamptz not null default now()
);

-- La création d'un compte ne confère jamais de rôle privilégié, quelles
-- que soient les métadonnées fournies par le client.
create function reviseo_private.create_profile()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles(user_id) values (new.id);
  return new;
end;
$$;
revoke all on function reviseo_private.create_profile() from public, anon, authenticated;
create trigger reviseo_create_profile after insert on auth.users
  for each row execute function reviseo_private.create_profile();

-- Prendre également en charge les éventuels comptes déjà créés.
insert into public.profiles(user_id)
select id from auth.users on conflict (user_id) do nothing;

create function reviseo_private.has_profile()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where user_id = (select auth.uid()));
$$;
create function reviseo_private.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where user_id = (select auth.uid()) and role = 'admin');
$$;
revoke all on function reviseo_private.has_profile(), reviseo_private.is_admin() from public, anon, authenticated;
grant execute on function reviseo_private.has_profile(), reviseo_private.is_admin() to authenticated;

create table public.education_levels (
  id text primary key check (id ~ '^[a-z0-9][a-z0-9_-]{0,79}$'),
  label text not null check (length(btrim(label)) > 0),
  sort_order integer not null default 0
);
create table public.subjects (
  id text primary key check (id ~ '^[a-z0-9][a-z0-9_-]{0,79}$'),
  label text not null check (length(btrim(label)) > 0)
);
create table public.chapters (
  id text primary key check (id ~ '^[a-z0-9][a-z0-9_-]{0,79}$'),
  education_level_id text not null references public.education_levels(id),
  subject_id text not null references public.subjects(id),
  label text not null check (length(btrim(label)) > 0)
);
create table public.quizzes (
  id text primary key check (id ~ '^[a-z0-9][a-z0-9_-]{0,79}$'),
  chapter_id text not null references public.chapters(id),
  published_version integer
);
create table public.quiz_versions (
  quiz_id text not null references public.quizzes(id),
  version integer not null check (version > 0),
  title text not null check (length(btrim(title)) > 0),
  description text,
  difficulty integer not null check (difficulty between 1 and 4),
  created_at timestamptz not null default now(),
  primary key (quiz_id, version)
);
alter table public.quizzes add constraint quizzes_current_version_fk
  foreign key (id, published_version) references public.quiz_versions(quiz_id, version);

create table public.questions (
  quiz_id text not null,
  quiz_version integer not null,
  question_id text not null check (question_id ~ '^[a-z0-9][a-z0-9_-]{0,79}$'),
  position integer not null check (position between 1 and 100),
  type text not null check (type = 'single_choice'),
  prompt text not null check (length(btrim(prompt)) > 0),
  options jsonb not null check (
    jsonb_typeof(options) = 'array' and jsonb_array_length(options) between 2 and 8
  ),
  skills text[] not null check (cardinality(skills) > 0),
  foreign key (quiz_id, quiz_version) references public.quiz_versions(quiz_id, version),
  primary key (quiz_id, quiz_version, question_id),
  unique (quiz_id, quiz_version, position)
);

-- Jamais exposé par PostgREST et aucun SELECT accordé aux utilisateurs.
create table reviseo_private.answer_keys (
  quiz_id text not null,
  quiz_version integer not null,
  question_id text not null,
  correct_option_id text not null,
  explanation text not null check (length(btrim(explanation)) > 0),
  foreign key (quiz_id, quiz_version, question_id)
    references public.questions(quiz_id, quiz_version, question_id),
  primary key (quiz_id, quiz_version, question_id)
);

create table public.attempts (
  id uuid primary key,
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  quiz_id text not null,
  quiz_version integer not null,
  quiz_title text not null,
  score integer not null check (score >= 0),
  total integer not null check (total between 1 and 100 and score <= total),
  completed_at timestamptz not null default now(),
  foreign key (quiz_id, quiz_version) references public.quiz_versions(quiz_id, version),
  unique (id, quiz_id, quiz_version)
);
create index attempts_user_completed_idx on public.attempts(user_id, completed_at desc);
create table public.attempt_answers (
  attempt_id uuid not null,
  quiz_id text not null,
  quiz_version integer not null,
  question_id text not null,
  selected_option_id text not null,
  correct_option_id text not null,
  is_correct boolean not null,
  explanation text not null,
  foreign key (attempt_id, quiz_id, quiz_version)
    references public.attempts(id, quiz_id, quiz_version) on delete cascade,
  foreign key (quiz_id, quiz_version, question_id)
    references public.questions(quiz_id, quiz_version, question_id),
  primary key (attempt_id, question_id)
);

-- Fermer toutes les tables : seuls les SELECT nécessaires sont accordés.
alter table public.profiles enable row level security;
alter table public.education_levels enable row level security;
alter table public.subjects enable row level security;
alter table public.chapters enable row level security;
alter table public.quizzes enable row level security;
alter table public.quiz_versions enable row level security;
alter table public.questions enable row level security;
alter table public.attempts enable row level security;
alter table public.attempt_answers enable row level security;
alter table reviseo_private.answer_keys enable row level security;

revoke all on public.profiles, public.education_levels, public.subjects, public.chapters,
  public.quizzes, public.quiz_versions, public.questions, public.attempts, public.attempt_answers
  from public, anon, authenticated;
revoke all on reviseo_private.answer_keys from public, anon, authenticated;
grant select on public.profiles, public.education_levels, public.subjects, public.chapters,
  public.quizzes, public.quiz_versions, public.questions, public.attempts, public.attempt_answers
  to authenticated;

create policy profiles_read on public.profiles for select to authenticated
  using (user_id = (select auth.uid()) or (select reviseo_private.is_admin()));

create policy levels_read on public.education_levels for select to authenticated
  using ((select reviseo_private.has_profile()));
create policy subjects_read on public.subjects for select to authenticated
  using ((select reviseo_private.has_profile()));
create policy chapters_read on public.chapters for select to authenticated
  using ((select reviseo_private.has_profile()));
create policy quizzes_read on public.quizzes for select to authenticated
  using (published_version is not null and (select reviseo_private.has_profile()));
create policy versions_read on public.quiz_versions for select to authenticated
  using (exists (
    select 1 from public.quizzes q where q.id = quiz_versions.quiz_id
      and q.published_version = quiz_versions.version
  ));
create policy questions_read on public.questions for select to authenticated
  using (exists (
    select 1 from public.quizzes q where q.id = questions.quiz_id
      and q.published_version = questions.quiz_version
  ));
create policy attempts_read on public.attempts for select to authenticated
  using (user_id = (select auth.uid()) or (select reviseo_private.is_admin()));
create policy attempt_answers_read on public.attempt_answers for select to authenticated
  using (exists (select 1 from public.attempts a where a.id = attempt_answers.attempt_id));

-- Catalogue : pas de corrigé, et chargement des questions à la demande.
create function public.get_catalog()
returns jsonb language sql stable security invoker set search_path = '' as $$
  select coalesce(jsonb_agg(
    jsonb_strip_nulls(jsonb_build_object(
      'schemaVersion', 1, 'id', q.id, 'version', v.version,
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

create function public.get_quiz(p_quiz_id text, p_version integer)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'schemaVersion', 1, 'id', q.id, 'version', v.version,
    'title', v.title, 'description', v.description, 'difficulty', v.difficulty,
    'educationLevel', l.label, 'subject', s.label, 'chapter', c.label,
    'questions', (select coalesce(jsonb_agg(
      jsonb_build_object('id', p.question_id, 'type', p.type, 'prompt', p.prompt,
        'options', p.options, 'skills', p.skills) order by p.position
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

-- Fonction interne, jamais accessible aux rôles de l'application.
create function reviseo_private.attempt_result(p_attempt_id uuid)
returns jsonb language sql stable security invoker set search_path = '' as $$
  select jsonb_build_object(
    'attemptId', a.id,
    'quizId', a.quiz_id, 'quizVersion', a.quiz_version,
    'score', a.score, 'total', a.total,
    'percentage', round(100.0*a.score/a.total)::integer,
    'answers', (select jsonb_agg(jsonb_build_object(
      'questionId', r.question_id, 'selectedOptionId', r.selected_option_id,
      'correctOptionId', r.correct_option_id, 'isCorrect', r.is_correct,
      'explanation', r.explanation
    ) order by p.position)
    from public.attempt_answers r
    join public.questions p on p.quiz_id=r.quiz_id
      and p.quiz_version=r.quiz_version and p.question_id=r.question_id
    where r.attempt_id=a.id)
  )
  from public.attempts a where a.id=p_attempt_id;
$$;
revoke all on function reviseo_private.attempt_result(uuid) from public, anon, authenticated;

-- Unique point d'écriture. Le score ET le propriétaire proviennent du serveur.
-- Une nouvelle tentative du même identifiant et des mêmes réponses est
-- idempotente (p. ex. en cas de réponse réseau perdue).
create function reviseo_private.submit_quiz(
  p_attempt_id uuid, p_quiz_id text, p_version integer, p_answers jsonb
)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_user_id uuid := auth.uid();
  v_existing public.attempts%rowtype;
  v_title text;
  v_total integer;
  v_score integer;
  v_saved_answers jsonb;
begin
  if v_user_id is null or not reviseo_private.has_profile() then
    raise exception 'AUTH_REQUIRED' using errcode = '42501';
  end if;
  if p_attempt_id is null or p_quiz_id is null or p_version is null
      or jsonb_typeof(p_answers) is distinct from 'object' then
    raise exception 'INVALID_ANSWERS' using errcode = '22023';
  end if;

  -- Verrou transactionnel par tentative, y compris si deux requêtes se croisent.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_attempt_id::text, 0));
  select * into v_existing from public.attempts where id=p_attempt_id;
  if found then
    if v_existing.user_id <> v_user_id or v_existing.quiz_id <> p_quiz_id
        or v_existing.quiz_version <> p_version then
      raise exception 'ATTEMPT_ID_CONFLICT' using errcode = '22023';
    end if;
    select jsonb_object_agg(question_id, selected_option_id)
      into v_saved_answers from public.attempt_answers where attempt_id=p_attempt_id;
    if v_saved_answers is distinct from p_answers then
      raise exception 'ATTEMPT_ID_CONFLICT' using errcode = '22023';
    end if;
    return reviseo_private.attempt_result(p_attempt_id);
  end if;

  select v.title into v_title
    from public.quizzes q
    join public.quiz_versions v on v.quiz_id=q.id and v.version=q.published_version
    where q.id=p_quiz_id and v.version=p_version;
  if not found then
    raise exception 'QUIZ_NOT_AVAILABLE' using errcode = '22023';
  end if;

  select count(*) into v_total from public.questions
    where quiz_id=p_quiz_id and quiz_version=p_version;
  if v_total < 1 or v_total > 100 or
    (select count(*) from jsonb_object_keys(p_answers)) <> v_total then
    raise exception 'INVALID_ANSWERS' using errcode = '22023';
  end if;

  -- Aucune réponse absente, inconnue, d'un autre type ou hors propositions.
  if exists (
    select 1 from public.questions q
    where q.quiz_id=p_quiz_id and q.quiz_version=p_version and (
      jsonb_typeof(p_answers->q.question_id) is distinct from 'string' or not exists (
        select 1 from jsonb_array_elements(q.options) o
        where o->>'id'=p_answers->>q.question_id
      )
    )
  ) then raise exception 'INVALID_ANSWERS' using errcode = '22023'; end if;

  -- Un corrigé absent ou ne correspondant pas aux choix rend le quiz invalide.
  if exists (
    select 1 from public.questions q
    left join reviseo_private.answer_keys k
      on k.quiz_id=q.quiz_id and k.quiz_version=q.quiz_version and k.question_id=q.question_id
    where q.quiz_id=p_quiz_id and q.quiz_version=p_version and (
      k.correct_option_id is null or not exists (
        select 1 from jsonb_array_elements(q.options) o where o->>'id'=k.correct_option_id
      )
    )
  ) then raise exception 'QUIZ_NOT_AVAILABLE' using errcode = '22023'; end if;

  select count(*) into v_score from reviseo_private.answer_keys k
    where k.quiz_id=p_quiz_id and k.quiz_version=p_version
      and k.correct_option_id = p_answers->>k.question_id;

  insert into public.attempts(id,user_id,quiz_id,quiz_version,quiz_title,score,total)
  values (p_attempt_id,v_user_id,p_quiz_id,p_version,v_title,v_score,v_total);

  insert into public.attempt_answers(
    attempt_id,quiz_id,quiz_version,question_id,selected_option_id,correct_option_id,is_correct,explanation
  )
  select p_attempt_id,k.quiz_id,k.quiz_version,k.question_id,
    p_answers->>k.question_id,k.correct_option_id,
    (p_answers->>k.question_id = k.correct_option_id),k.explanation
  from reviseo_private.answer_keys k
  where k.quiz_id=p_quiz_id and k.quiz_version=p_version;

  return reviseo_private.attempt_result(p_attempt_id);
end;
$$;
revoke all on function reviseo_private.submit_quiz(uuid,text,integer,jsonb) from public, anon, authenticated;
grant execute on function reviseo_private.submit_quiz(uuid,text,integer,jsonb) to authenticated;

-- Le wrapper exposé ne possède pas de privilège supplémentaire ; la fonction
-- privilégiée est isolée dans le schéma privé et contrôle auth.uid().
create function public.submit_quiz(
  p_attempt_id uuid, p_quiz_id text, p_version integer, p_answers jsonb
)
returns jsonb language sql volatile security invoker set search_path = '' as $$
  select reviseo_private.submit_quiz(p_attempt_id,p_quiz_id,p_version,p_answers);
$$;

revoke all on function public.get_catalog(), public.get_quiz(text,integer),
  public.submit_quiz(uuid,text,integer,jsonb) from public, anon, authenticated;
grant execute on function public.get_catalog(), public.get_quiz(text,integer),
  public.submit_quiz(uuid,text,integer,jsonb) to authenticated;

commit;
