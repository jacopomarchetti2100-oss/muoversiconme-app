-- =====================================================================
-- Muoversi con Me · passo 6: commento AUDIO dell'allenatore sui video del cliente
-- (oltre al commento scritto che c'è già)
-- Da eseguire UNA volta in SQL Editor. NON cancella dati: aggiunge due colonne.
-- I file vanno nella cartella "audio" che esiste già (passo 3), con le stesse regole:
-- li registra solo l'allenatore, li ascoltano solo lui e il cliente.
-- =====================================================================
alter table public.video add column if not exists commento_audio text;          -- posizione del file nella cartella "audio"
alter table public.video add column if not exists commento_audio_durata real;   -- secondi
