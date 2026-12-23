/* Muoversi con Me · serve solo a rendere l'app installabile.
   NON salva copie della pagina: ogni volta si scarica la versione appena caricata su GitHub,
   quindi gli aggiornamenti arrivano subito anche nell'app installata. */
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', () => {});   /* lascia passare tutto alla rete, senza cache */
