-- =====================================================================
-- Neon Maze — NDI 2026 : backend Supabase (PostgreSQL + PostgREST)
-- À exécuter dans Supabase > SQL Editor.
-- Le client n'écrit JAMAIS directement dans la table : il passe par la
-- fonction RPC submit_score (validation + anti-triche basique).
-- =====================================================================

create table if not exists public.scores (
  id              bigint generated always as identity primary key,
  pseudo          text        not null check (pseudo ~ '^[A-Za-z0-9_-]{2,16}$'),
  score           integer     not null check (score >= 0),
  doors           integer     not null check (doors >= 0),
  rooms           integer     not null check (rooms >= 0),
  shots           integer     not null check (shots >= 0),
  clicks          integer     not null default 0 check (clicks >= 0),
  survival_time   real        not null check (survival_time >= 0),
  client_version  text,
  created_at      timestamptz not null default now()
);

-- Migration si la table existait déjà (v1 sans "clicks")
alter table public.scores add column if not exists clicks integer not null default 0 check (clicks >= 0);

create index if not exists scores_score_idx   on public.scores (score desc);
create index if not exists scores_pseudo_idx  on public.scores (pseudo, created_at desc);

-- RLS : lecture publique, aucune écriture directe.
alter table public.scores enable row level security;

drop policy if exists "scores are readable" on public.scores;
create policy "scores are readable" on public.scores
  for select to anon, authenticated using (true);

-- Vue classement : meilleur run de chaque pseudo.
-- (drop : PostgreSQL refuse d'insérer une colonne dans une vue existante)
drop view if exists public.leaderboard;
create view public.leaderboard
with (security_invoker = true) as
  select distinct on (pseudo)
         pseudo, score, doors, rooms, shots, clicks, survival_time, created_at
  from public.scores
  order by pseudo, score desc, created_at asc;

grant select on public.leaderboard to anon, authenticated;

drop function if exists public.submit_score(text, integer, integer, integer, integer, real, text);

-- ---------------------------------------------------------------------
-- RPC : soumission validée côté serveur
-- Bornes déduites des règles du jeu :
--   max par salle = 10 + 50 s × 2 = 110 pts, + 6 pts max par symbole de porte
--   + combos (JACKPOT 50, MIROIR 20)
--   => score <= portes × 140 (marge incluse)
-- ---------------------------------------------------------------------
create or replace function public.submit_score(
  p_pseudo          text,
  p_score           integer,
  p_doors           integer,
  p_rooms           integer,
  p_shots           integer,
  p_clicks          integer,
  p_survival_time   real,
  p_client_version  text default null
) returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if p_pseudo is null or p_pseudo !~ '^[A-Za-z0-9_-]{2,16}$' then
    raise exception 'invalid pseudo' using errcode = '22023';
  end if;
  if p_score < 0 or p_doors < 0 or p_rooms < 0 or p_shots < 0 or p_clicks < 0 or p_survival_time < 0 then
    raise exception 'negative values' using errcode = '22023';
  end if;
  if p_rooms > p_doors then
    raise exception 'rooms > doors' using errcode = '22023';
  end if;
  if p_score > p_doors * 140 then
    raise exception 'implausible score' using errcode = '22023';
  end if;
  if p_survival_time < p_rooms * 5 then
    raise exception 'implausible time' using errcode = '22023';
  end if;
  -- Limite : 1 envoi par pseudo toutes les 10 secondes
  if exists (
    select 1 from public.scores
    where pseudo = p_pseudo and created_at > now() - interval '10 seconds'
  ) then
    raise exception 'rate limited' using errcode = '22023';
  end if;

  insert into public.scores (pseudo, score, doors, rooms, shots, clicks, survival_time, client_version)
  values (p_pseudo, p_score, p_doors, p_rooms, p_shots, p_clicks, p_survival_time, p_client_version);
end;
$$;

revoke all on function public.submit_score(text, integer, integer, integer, integer, integer, real, text) from public;
grant execute on function public.submit_score(text, integer, integer, integer, integer, integer, real, text) to anon, authenticated;

-- Optionnel : diffusion temps réel (Supabase Realtime) des nouveaux scores.
-- Le client Godot fait du polling toutes les 10 s par défaut ; pour du vrai push,
-- s'abonner au canal "realtime:public:scores" via WebSocketPeer.
-- alter publication supabase_realtime add table public.scores;
