-- =====================================================================
-- Muoversi con Me · passo 7: sessioni di allenamento + link di esempio
-- Da eseguire UNA volta in SQL Editor, dopo 06-commento-audio.sql.
-- NON cancella dati: aggiunge tabelle e colonne nuove.
-- Gli esercizi che esistono già finiscono in una "Sessione 1" della loro settimana.
-- Si può rieseguire senza problemi.
-- =====================================================================

-- ---------- le sessioni: ogni settimana ne ha quante ne vuole l'allenatore ----------
create table if not exists public.sessioni (
  id         uuid primary key default gen_random_uuid(),
  cliente_id uuid not null references public.profili on delete cascade,
  settimana  int  not null default 1,
  ordine     int  not null default 1,
  nome       text not null default '',          -- es. "Gambe"; vuoto = solo "Sessione 1"
  creata_il  timestamptz not null default now()
);
create index if not exists sessioni_cliente_idx on public.sessioni (cliente_id, settimana, ordine);

-- ogni esercizio appartiene a una sessione; il link (Drive) mostra come si fa
alter table public.esercizi add column if not exists sessione_id uuid references public.sessioni on delete cascade;
alter table public.esercizi add column if not exists link text;
create index if not exists esercizi_sessione_idx on public.esercizi (sessione_id);

-- ---------- tempo ed effort: il cliente li segna UNA volta, a fine sessione ----------
create table if not exists public.resoconti_sessioni (
  sessione_id   uuid primary key references public.sessioni on delete cascade,
  cliente_id    uuid not null default auth.uid() references public.profili on delete cascade,
  minuti        int  check (minuti between 1 and 600),
  difficolta    text check (difficolta in ('facile', 'moderato', 'difficile', 'estremo')),
  aggiornato_il timestamptz not null default now()
);
create index if not exists resoconti_sessioni_cliente_idx on public.resoconti_sessioni (cliente_id);

-- ---------- gli esercizi di oggi vanno in "Sessione 1" della loro settimana ----------
insert into public.sessioni (cliente_id, settimana, ordine, nome)
select distinct e.cliente_id, coalesce(e.settimana, 1), 1, ''
from public.esercizi e
where e.sessione_id is null
  and not exists (select 1 from public.sessioni s
                  where s.cliente_id = e.cliente_id and s.settimana = coalesce(e.settimana, 1));

update public.esercizi e
set sessione_id = (select s.id from public.sessioni s
                   where s.cliente_id = e.cliente_id and s.settimana = coalesce(e.settimana, 1)
                   order by s.ordine, s.creata_il limit 1)
where e.sessione_id is null;

-- ---------- regole di accesso ----------
alter table public.sessioni enable row level security;
alter table public.resoconti_sessioni enable row level security;
grant select, insert, update, delete on public.sessioni to authenticated;
grant select, insert, update on public.resoconti_sessioni to authenticated;

do $$
begin
  -- sessioni: il cliente le legge, il suo allenatore le crea/modifica/cancella
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'sessioni' and policyname = 'sessioni: leggo') then
    create policy "sessioni: leggo" on public.sessioni for select
      using (cliente_id = auth.uid() or public.mio_cliente(cliente_id));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'sessioni' and policyname = 'sessioni: gestisce l''allenatore') then
    create policy "sessioni: gestisce l'allenatore" on public.sessioni for all
      using (public.mio_cliente(cliente_id)) with check (public.mio_cliente(cliente_id));
  end if;

  -- tempo ed effort: il cliente scrive i suoi, l'allenatore li legge
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'resoconti_sessioni' and policyname = 'resoconti sessioni: leggo') then
    create policy "resoconti sessioni: leggo" on public.resoconti_sessioni for select
      using (cliente_id = auth.uid() or public.mio_cliente(cliente_id));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'resoconti_sessioni' and policyname = 'resoconti sessioni: scrivo i miei') then
    create policy "resoconti sessioni: scrivo i miei" on public.resoconti_sessioni for insert
      with check (cliente_id = auth.uid()
                  and exists (select 1 from public.sessioni s where s.id = sessione_id and s.cliente_id = auth.uid()));
  end if;
  if not exists (select 1 from pg_policies where schemaname = 'public' and tablename = 'resoconti_sessioni' and policyname = 'resoconti sessioni: correggo i miei') then
    create policy "resoconti sessioni: correggo i miei" on public.resoconti_sessioni for update
      using (cliente_id = auth.uid())
      with check (cliente_id = auth.uid()
                  and exists (select 1 from public.sessioni s where s.id = sessione_id and s.cliente_id = auth.uid()));
  end if;
end $$;
