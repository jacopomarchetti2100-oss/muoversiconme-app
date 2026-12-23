-- =====================================================================
-- Muoversi con Me · passo 8: colore delle sessioni, nota del cliente sul video,
-- commenti del coach "letti" dal cliente
-- Da eseguire UNA volta in SQL Editor, dopo 07-sessioni-link.sql.
-- NON cancella dati: aggiunge solo colonne. Si può rieseguire.
-- =====================================================================

-- colore scelto dall'allenatore per la sessione (vuoto = verde)
alter table public.sessioni add column if not exists colore text;
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'sessioni_colore_valido') then
    alter table public.sessioni add constraint sessioni_colore_valido
      check (colore is null or colore in ('verde', 'blu', 'viola', 'rosa', 'arancio', 'giallo', 'azzurro', 'rosso'));
  end if;
end $$;

-- nota che il cliente scrive sotto il suo video, per il coach
alter table public.video add column if not exists nota_cliente text;
alter table public.video add column if not exists nota_cliente_il timestamptz;

-- quando il cliente ha segnato come "letto" il commento del coach
alter table public.video add column if not exists commento_letto_il timestamptz;

-- (le regole di accesso ci sono già: il cliente aggiorna i suoi video, il coach quelli dei suoi clienti)
