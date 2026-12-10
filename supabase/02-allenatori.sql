-- =====================================================================
-- Muoversi con Me · passo 2: ogni allenatore vede solo i SUOI clienti
-- Da eseguire UNA volta in SQL Editor, dopo schema.sql.
-- Non cancella dati: aggiunge "chi segue chi" e cambia le regole di accesso.
-- =====================================================================

-- ---------- chi segue chi ----------
alter table public.profili
  add column if not exists coach_id uuid references public.profili on delete set null;
create index if not exists profili_coach_idx on public.profili (coach_id);

-- true se il cliente indicato è seguito da chi fa la richiesta
create or replace function public.mio_cliente(cliente uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.profili c
    join public.profili io on io.id = auth.uid() and io.ruolo = 'coach'
    where c.id = cliente and c.coach_id = io.id
  );
$$;

-- l'allenatore del cliente che fa la richiesta (per mostrare nome e chat)
create or replace function public.mio_coach() returns uuid
language sql stable security definer set search_path = public as $$
  select coach_id from public.profili where id = auth.uid();
$$;

-- Dall'app nessuno può cambiare ruolo o allenatore: lo fai solo tu dal pannello Supabase
create or replace function public.blocca_ruolo() returns trigger
language plpgsql as $$
begin
  if auth.uid() is not null and (new.ruolo is distinct from old.ruolo or new.coach_id is distinct from old.coach_id) then
    raise exception 'Ruolo e allenatore si cambiano solo dal pannello Supabase';
  end if;
  return new;
end $$;
drop trigger if exists proteggi_ruolo on public.profili;
create trigger proteggi_ruolo before update on public.profili
  for each row execute function public.blocca_ruolo();

-- =====================================================================
-- NUOVE REGOLE (tolgono il "il coach vede tutto")
-- =====================================================================

-- profili
drop policy if exists "profilo: leggo il mio, il coach tutti" on public.profili;
drop policy if exists "profilo: modifica solo il coach" on public.profili;
create policy "profilo: il mio, i miei clienti, il mio allenatore" on public.profili for select
  using (id = auth.uid() or coach_id = auth.uid() or id = public.mio_coach());
create policy "profilo: l'allenatore aggiorna i suoi clienti" on public.profili for update
  using (public.mio_cliente(id)) with check (public.mio_cliente(id));

-- esercizi (le schede): il cliente legge, il suo allenatore crea/modifica/cancella
drop policy if exists "esercizi: leggo i miei, il coach tutti" on public.esercizi;
drop policy if exists "esercizi: gestisce il coach" on public.esercizi;
create policy "esercizi: leggo i miei, l'allenatore quelli dei suoi" on public.esercizi for select
  using (cliente_id = auth.uid() or public.mio_cliente(cliente_id));
create policy "esercizi: l'allenatore gestisce le schede dei suoi" on public.esercizi for all
  using (public.mio_cliente(cliente_id)) with check (public.mio_cliente(cliente_id));

-- video: il cliente carica, il suo allenatore guarda e commenta
drop policy if exists "video: leggo i miei, il coach tutti" on public.video;
drop policy if exists "video: il cliente sostituisce i suoi, il coach commenta" on public.video;
drop policy if exists "video: cancella il proprietario o il coach" on public.video;
create policy "video: leggo i miei, l'allenatore quelli dei suoi" on public.video for select
  using (cliente_id = auth.uid() or public.mio_cliente(cliente_id));
create policy "video: il cliente sostituisce, l'allenatore commenta" on public.video for update
  using (cliente_id = auth.uid() or public.mio_cliente(cliente_id));
create policy "video: cancella il cliente o il suo allenatore" on public.video for delete
  using (cliente_id = auth.uid() or public.mio_cliente(cliente_id));

-- chat
drop policy if exists "chat: leggo la mia, il coach tutte" on public.messaggi;
drop policy if exists "chat: scrivo nella mia, il coach in tutte" on public.messaggi;
create policy "chat: leggo la mia, l'allenatore quelle dei suoi" on public.messaggi for select
  using (cliente_id = auth.uid() or public.mio_cliente(cliente_id));
create policy "chat: scrivo nella mia, l'allenatore in quelle dei suoi" on public.messaggi for insert
  with check (autore_id = auth.uid() and (cliente_id = auth.uid() or public.mio_cliente(cliente_id)));

-- file video nello storage (cartella = id del cliente)
drop policy if exists "storage: leggo i miei video, il coach tutti" on storage.objects;
drop policy if exists "storage: cancello i miei, il coach tutti" on storage.objects;
create policy "storage: leggo i miei, l'allenatore quelli dei suoi" on storage.objects for select
  using (bucket_id = 'video' and ((storage.foldername(name))[1] = auth.uid()::text
         or public.mio_cliente(((storage.foldername(name))[1])::uuid)));
create policy "storage: cancello i miei, l'allenatore quelli dei suoi" on storage.objects for delete
  using (bucket_id = 'video' and ((storage.foldername(name))[1] = auth.uid()::text
         or public.mio_cliente(((storage.foldername(name))[1])::uuid)));

-- la vecchia funzione "sono coach di tutti" non serve più alle regole
-- (resta per compatibilità, non dà più accesso a nulla da sola)
