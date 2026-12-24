-- =====================================================================
-- Muoversi con Me · passo 10: libreria degli esercizi del coach
-- Da eseguire UNA volta in SQL Editor, dopo 09-foto-profilo.sql.
-- NON cancella dati: aggiunge solo una tabella nuova.
-- Si può rieseguire senza problemi.
--
-- Ogni coach ha la SUA libreria (nome dell'esercizio + link di esempio):
-- quando scrive il nome di un esercizio, l'app gli suggerisce quelli della libreria
-- e mette il link da sola. Gli altri coach e i clienti non la vedono.
-- =====================================================================

create table if not exists public.libreria_esercizi (
  id        uuid primary key default gen_random_uuid(),
  coach_id  uuid not null default auth.uid() references public.profili on delete cascade,
  nome      text not null check (length(btrim(nome)) between 1 and 200),
  link      text check (link is null or length(link) <= 2000),
  -- il nome in minuscolo, senza spazi ai lati: serve a non avere doppioni ("Squat" = "squat ")
  chiave    text generated always as (lower(btrim(nome))) stored,
  creato_il timestamptz not null default now(),
  unique (coach_id, chiave)
);

alter table public.libreria_esercizi enable row level security;

-- solo chi è coach, e solo sulla propria libreria
create or replace function public.sono_coach() returns boolean
  language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profili where id = auth.uid() and ruolo = 'coach');
$$;
revoke all on function public.sono_coach() from public, anon;
grant execute on function public.sono_coach() to authenticated;

drop policy if exists "libreria: guardo la mia"    on public.libreria_esercizi;
drop policy if exists "libreria: aggiungo"         on public.libreria_esercizi;
drop policy if exists "libreria: modifico la mia"  on public.libreria_esercizi;
drop policy if exists "libreria: cancello la mia"  on public.libreria_esercizi;

create policy "libreria: guardo la mia" on public.libreria_esercizi
  for select to authenticated using (coach_id = auth.uid() and public.sono_coach());
create policy "libreria: aggiungo" on public.libreria_esercizi
  for insert to authenticated with check (coach_id = auth.uid() and public.sono_coach());
create policy "libreria: modifico la mia" on public.libreria_esercizi
  for update to authenticated using (coach_id = auth.uid() and public.sono_coach())
  with check (coach_id = auth.uid() and public.sono_coach());
create policy "libreria: cancello la mia" on public.libreria_esercizi
  for delete to authenticated using (coach_id = auth.uid() and public.sono_coach());

revoke all on public.libreria_esercizi from anon;
grant select, insert, update, delete on public.libreria_esercizi to authenticated;
