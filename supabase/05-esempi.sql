-- =====================================================================
-- Muoversi con Me · passo 5: foto o video di esempio per ogni esercizio
-- (l'allenatore mostra al cliente come si esegue l'esercizio)
-- Da eseguire UNA volta in SQL Editor, dopo 04-tempo-difficolta.sql.
-- NON cancella dati: aggiunge due colonne, una cartella e le sue regole. Si può rieseguire.
-- =====================================================================

alter table public.esercizi add column if not exists esempio text;        -- posizione del file nella cartella "esempi"
alter table public.esercizi add column if not exists esempio_tipo text    -- 'foto' oppure 'video'
  check (esempio_tipo in ('foto', 'video'));

-- cartella privata "esempi" (sottocartella = id del cliente), max 50 MB a file (limite del piano gratuito)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('esempi', 'esempi', false, 52428800,
        array['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'video/mp4', 'video/quicktime', 'video/webm'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

do $$
begin
  -- il cliente guarda i suoi esempi, l'allenatore quelli dei suoi clienti
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'esempi: guardo') then
    create policy "esempi: guardo" on storage.objects for select
      using (bucket_id = 'esempi' and ((storage.foldername(name))[1] = auth.uid()::text
             or public.mio_cliente(((storage.foldername(name))[1])::uuid)));
  end if;
  -- solo l'allenatore carica e cancella, e solo nelle cartelle dei suoi clienti
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'esempi: carica allenatore') then
    create policy "esempi: carica allenatore" on storage.objects for insert
      with check (bucket_id = 'esempi' and public.mio_cliente(((storage.foldername(name))[1])::uuid));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'esempi: cancella allenatore') then
    create policy "esempi: cancella allenatore" on storage.objects for delete
      using (bucket_id = 'esempi' and public.mio_cliente(((storage.foldername(name))[1])::uuid));
  end if;
end $$;
