-- Réviséo : entraînement flashcards. Les corrigés sont volontairement accessibles
-- à l'élève dans les paquets (auto-apprentissage, pas une évaluation certifiée).
begin;
create table public.flash_decks (
  id text not null check (id ~ '^[a-z0-9][a-z0-9_-]{0,79}$'),
  version integer not null check (version > 0),
  deck jsonb not null check (jsonb_typeof(deck) = 'object'
    and deck->>'id' is not null and deck->>'id' = id
    and deck->>'version' is not null and deck->>'version' = version::text
    and jsonb_typeof(deck->'cards') is not distinct from 'array'
    and jsonb_array_length(deck->'cards') between 1 and 250
    and octet_length(deck::text) <= 1500000),
  primary key (id, version)
);
create table public.flash_attempts (
  id uuid primary key,
  user_id uuid not null references public.profiles(user_id) on delete cascade,
  deck_key text not null check(length(deck_key) between 1 and 5000),
  level integer not null check(level between 1 and 4),
  hint_mode boolean not null default true,
  total integer not null check(total between 1 and 5000),
  first_correct jsonb not null check(jsonb_typeof(first_correct) = 'array' and jsonb_array_length(first_correct) <= total),
  unresolved jsonb not null check(jsonb_typeof(unresolved) = 'array' and jsonb_array_length(unresolved) <= total),
  seen jsonb not null check(jsonb_typeof(seen) = 'object' and octet_length(seen::text) < 500000),
  completed_at timestamptz not null default now()
);
create index flash_attempts_user_idx on public.flash_attempts(user_id, completed_at desc);
alter table public.flash_decks enable row level security;
alter table public.flash_attempts enable row level security;
revoke all on public.flash_decks, public.flash_attempts from public, anon, authenticated;
grant select, insert on public.flash_decks to authenticated;
grant select on public.flash_attempts to authenticated;
grant insert (id,user_id,deck_key,level,hint_mode,total,first_correct,unresolved,seen) on public.flash_attempts to authenticated;
create policy flash_decks_read on public.flash_decks for select to authenticated using ((select reviseo_private.has_profile()));
create policy flash_decks_admin_insert on public.flash_decks for insert to authenticated with check ((select reviseo_private.is_admin()));
create policy flash_attempts_read on public.flash_attempts for select to authenticated using (user_id = (select auth.uid()) or (select reviseo_private.is_admin()));
create policy flash_attempts_insert on public.flash_attempts for insert to authenticated with check (user_id = (select auth.uid()) and (select reviseo_private.has_profile()));
commit;
