-- =====================================================================
-- Muoversi con Me · passo 4: tempo di allenamento e difficoltà per esercizio
-- Da eseguire UNA volta in SQL Editor, dopo 03-settimane-audio.sql.
-- NON cancella dati: crea solo una tabella nuova. Si può rieseguire.
-- =====================================================================

-- Quello che il cliente segna dopo aver fatto un esercizio (uno per esercizio)
create table if not exists public.resoconti (
  esercizio_id  uuid primary key references public.esercizi on delete cascade,
  cliente_id    uuid not null default auth.uid() references public.profili on delete cascade,
  minuti        int  check (minuti between 1 and 600),                                   -- tempo di allenamento
  difficolta    text check (difficolta in ('facile', 'moderato', 'difficile', 'estremo')),
  aggiornato_il timestamptz not null default now()
);
create index if not exists resoconti_cliente_idx on public.resoconti (cliente_id);

alter table public.resoconti enable row level security;
grant select, insert, update on public.resoconti to authenticated;

-- regole (create solo se non esistono già)
do $$
begin
  -- il cliente legge i suoi, l'allenatore quelli dei suoi clienti
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'resoconti' and policyname = 'resoconti: leggo') then
    create policy "resoconti: leggo" on public.resoconti for select
      using (cliente_id = auth.uid() or public.mio_cliente(cliente_id));
  end if;
  -- solo il cliente scrive, e solo sui SUOI esercizi
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'resoconti' and policyname = 'resoconti: scrivo i miei') then
    create policy "resoconti: scrivo i miei" on public.resoconti for insert
      with check (cliente_id = auth.uid()
                  and exists (select 1 from public.esercizi e where e.id = esercizio_id and e.cliente_id = auth.uid()));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'resoconti' and policyname = 'resoconti: correggo i miei') then
    create policy "resoconti: correggo i miei" on public.resoconti for update
      using (cliente_id = auth.uid())
      with check (cliente_id = auth.uid()
                  and exists (select 1 from public.esercizi e where e.id = esercizio_id and e.cliente_id = auth.uid()));
  end if;
end $$;
