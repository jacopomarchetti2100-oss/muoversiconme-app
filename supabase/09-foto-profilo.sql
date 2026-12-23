-- =====================================================================
-- Muoversi con Me · passo 9: foto profilo
-- Ognuno (cliente o allenatore) carica dall'app la propria foto.
-- La vedono solo: la persona stessa, il suo allenatore / i suoi clienti.
-- Da eseguire UNA volta in SQL Editor, dopo 08-colori-note-letto.sql.
-- NON cancella dati. Si può rieseguire.
-- =====================================================================

-- posizione della foto nella cartella "foto" (es. <id utente>/profilo-123.jpg)
alter table public.profili add column if not exists foto text;

-- Ognuno cambia SOLO la propria foto (non nome, settimana o altro)
create or replace function public.imposta_foto(percorso text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Accesso richiesto'; end if;
  if percorso is not null and split_part(percorso, '/', 1) <> auth.uid()::text then
    raise exception 'Percorso della foto non valido';
  end if;
  update public.profili set foto = percorso where id = auth.uid();
end $$;
revoke all on function public.imposta_foto(text) from public, anon;
grant execute on function public.imposta_foto(text) to authenticated;

-- cartella privata "foto" (sottocartella = id dell'utente), max 5 MB, solo immagini
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('foto', 'foto', false, 5242880, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

do $$
begin
  -- vedo la mia foto, quelle dei miei clienti e quella del mio allenatore
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'foto: guardo') then
    create policy "foto: guardo" on storage.objects for select
      using (bucket_id = 'foto' and (
        (storage.foldername(name))[1] = auth.uid()::text
        or (storage.foldername(name))[1] = public.mio_coach()::text
        or public.mio_cliente(((storage.foldername(name))[1])::uuid)));
  end if;
  -- carico, sostituisco e cancello solo nella mia cartella
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'foto: carico la mia') then
    create policy "foto: carico la mia" on storage.objects for insert
      with check (bucket_id = 'foto' and (storage.foldername(name))[1] = auth.uid()::text);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'foto: sostituisco la mia') then
    create policy "foto: sostituisco la mia" on storage.objects for update
      using (bucket_id = 'foto' and (storage.foldername(name))[1] = auth.uid()::text);
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'foto: cancello la mia') then
    create policy "foto: cancello la mia" on storage.objects for delete
      using (bucket_id = 'foto' and (storage.foldername(name))[1] = auth.uid()::text);
  end if;
end $$;
