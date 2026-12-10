-- =====================================================================
-- Muoversi con Me · passo 3: schede divise per settimana + note audio
-- Da eseguire UNA volta in SQL Editor, dopo schema.sql e 02-allenatori.sql.
-- NON cancella dati: aggiunge colonne, una cartella "audio" e le sue regole.
-- Si può rieseguire senza danni.
-- =====================================================================

-- ---------- esercizi: a quale settimana appartengono + nota audio ----------
alter table public.esercizi add column if not exists settimana int not null default 1;
alter table public.esercizi add column if not exists nota_audio text;          -- posizione del file nella cartella "audio"
alter table public.esercizi add column if not exists nota_audio_durata real;   -- secondi
create index if not exists esercizi_cliente_settimana_idx on public.esercizi (cliente_id, settimana, ordine);

-- gli esercizi che esistono già vanno nella settimana in corso del loro cliente
-- (solo quelli ancora a 1, così rieseguendo non si sposta niente)
update public.esercizi e set settimana = p.settimana
  from public.profili p
  where p.id = e.cliente_id and e.settimana = 1 and p.settimana <> 1;

-- ---------- cartella privata "audio" (cartella = id del cliente) ----------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('audio', 'audio', false, 5242880,   -- 5 MB: bastano per 2 minuti
        array['audio/webm', 'audio/mp4', 'audio/ogg', 'audio/mpeg', 'audio/aac', 'audio/x-m4a', 'audio/wav'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

-- regole della cartella "audio" (create solo se non esistono già: così si può rieseguire)
do $$
begin
  -- il cliente ascolta le sue note, l'allenatore quelle dei suoi clienti
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'audio: ascolto') then
    create policy "audio: ascolto" on storage.objects for select
      using (bucket_id = 'audio' and ((storage.foldername(name))[1] = auth.uid()::text
             or public.mio_cliente(((storage.foldername(name))[1])::uuid)));
  end if;
  -- solo l'allenatore registra le note audio, e solo nelle cartelle dei suoi clienti
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'audio: carica allenatore') then
    create policy "audio: carica allenatore" on storage.objects for insert
      with check (bucket_id = 'audio' and public.mio_cliente(((storage.foldername(name))[1])::uuid));
  end if;
  -- solo l'allenatore le cancella
  if not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'audio: cancella allenatore') then
    create policy "audio: cancella allenatore" on storage.objects for delete
      using (bucket_id = 'audio' and public.mio_cliente(((storage.foldername(name))[1])::uuid));
  end if;
end $$;
