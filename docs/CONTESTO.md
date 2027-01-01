# Contesto del progetto

Aggiornato al 1 gennaio 2027. Quando cambia qualcosa di importante, aggiorna questo file.

## Da dove nasce
Treasure Rush è un gioco di carte fisico, usato in una caccia al tesoro dal vivo a Forte Cavalli. Questo progetto riproduce **solo i duelli** ed è ormai la fonte principale: la vecchia app companion non serve più. Il `README.md` spiega l'architettura, anche come spunto per altri giochi di carte: va aggiornato quando cambia.

## Cosa c'è oggi
- 129 carte giocabili con i loro effetti, più le 8 Carte Vuoto. IA facile, normale, **Spietata** e **Cheater** (dalla 2.19): la prima prova le mosse in anticipo, la seconda vede anche le tue carte. Il livello è dichiarato sul tavolo, tranne nella Storia, dove si cambia dal pannello amministratore e di base resta Normale (scelte dell'utente).
- Editor dei mazzi: al centro le carte del mazzo, elenco completo e lista dei mazzi in due pannelli a scomparsa, un clic sceglie e due aggiungono, carta in grande tenendo premuto. I mazzi di base non si modificano, quelli del giocatore stanno in `user://mazzi.json`. Codici da copiare e importare, statistiche. Massimo 3 copie per carta, **1 per le Bianche**.
- **Tutte le carte** (dalla 2.7): bacheca dal menu con ricerca, colori e carta in grande, solo da guardare. `ui/gallery.gd`.
- Carte giocabili con clic o trascinamento, anche per il riordino del Delfino.
- Attacchi su slot vuoto che crescono col Valore: fino a 10, 11-20, 21-98, 99 o più (effetto cosmico). Da 21 in su vanno sempre a x1, anche nei duelli veloci (dalla 3.2.1, scelta dell'utente).
- **Canzoni dell'utente** (65, fatte con Suno, in `assets/audio/songs/`): menu, editor, battaglia, quasi vittoria, quasi sconfitta, fine partita, 9 per la Storia, 16 per la Storia Segreta e, dalla 2.31, 22 per la Scalata (due versioni per ogni momento). Dalle Opzioni si ascoltano e si spengono una per una. Elenco e regole in `ui/playlist.gd`. Gli effetti sonori sono sintetizzati (`tools/make_audio.py`) e all'utente piacciono così.
- **Vista 3D** del tavolo, con un pulsante durante il duello (anche online). La scelta viene ricordata.
- **Menu** (dalla 2.24): tre pulsanti grandi, Storia, Duello Libero e Gioca online, e sotto il resto. Dalla 2.25 il quarto è la Scalata.
- **Duello Libero** (dalla 2.24): contro il computer, con mazzi, avversario e regole a scelta. Modalità veloci "Classica" (10 Token, 3 passi, +1 ogni 10 turni) ed "Epica" (30, 5, ogni 2: come gioca di solito l'utente), più fino a 6 salvate dal giocatore sul dispositivo. `ui/free_duel.gd`.
- **Scalata** (dalla 2.25, regole dell'utente): classificata con account. Si parte da Bronzo I con 10 Token e 30 carte (un mazzo e 5 Comuni; dalla 2.26 i mazzi hanno 15 carte Blu, Rosse o Verdi e 10 degli altri due colori, scelta dell'utente: di un colore solo perdevano sempre), si sale fino a Maestro III. Token che si guadagnano e si spendono, mai sotto 10; in duello al massimo 30 e con 5 di vantaggio (scelte dell'utente). Bustine, negozio del giorno, Officina con i Frammenti, classifica, rank nel profilo. Se manca un avversario arriva un bot con il segno "BOT", sempre più forte. 5 passi, +1 ogni 10 turni. Prima di ogni duello la **Card Ban Phase**: ognuno banna una carta, per tutti e due, e ritocca il mazzo. Dalla 2.29 le carte bannate (all'inizio Olam'Akhel) escono da sole dai mazzi: al loro posto un'altra carta del giocatore o una Comune in regalo, con un avviso; la bannata resta sua, e dalla 3.2.0 si può creare nell'Officina. Lì si creano quante copie si vuole, anche oltre quelle permesse nei mazzi (scelte dell'utente). Nella Card Ban Phase, invece, se le carte non bastano arrivano prestiti (Comuni, Non Comuni, Rare) solo per quel duello. Sono due liste diverse (scelte dell'utente). Dal pannello amministratore si regolano ban list, lista della Ban Phase, probabilità, prezzi e Frammenti. Dalla 2.27 la linguetta "Guida" spiega rank e regole, e la Bacheca del profilo mostra gli stemmi raggiunti, che non si perdono. Dalla 2.28 lo sfondo ha il colore del rank (arcobaleno a Maestro), ci sono animazioni per bustine, Officina e vittorie, e in duello si vedono i profili di entrambi. Dalla 2.31 ha le sue musiche: una per rank, menu, Ban Phase, quasi vittoria, quasi sconfitta e un motivo breve quando si cambia divisione (scelte dell'utente). `docs/wiki/Scalata.md`.
- **Modalità esperto** dal Duello Libero: regole libere contro l'IA, "Controlla carte e motore" (dati delle carte e 200 partite casuali) e modalità debug: carte avversarie visibili, Token, segnalino e carte modificabili, spiegazione di ogni Valore, controlli a ogni mossa.
- **Avvio**: al posto del logo di Godot, titolo grande con uno swoosh sul vuoto cosmico che da blu diventa viola. Nel menu quattro carte a caso, una per colore.
- **Scarti consultabili** (dalla 2.4): un clic sugli scarti, tuoi o avversari, mostra quali carte ci sono. Sui mazzi no (scelta dell'utente).
- **Opzioni** dal menu e durante il duello: volumi, muto, vista 3D ed effetti grafici da spegnere sui dispositivi deboli.
- **Aggiornamenti**: il menu avvisa quando c'è una versione nuova su GitHub (`elgabroGit/treasure-rush-battle-sim`, pubblico). Su Windows si scarica e si installa da sola, su Android si apre il download dell'APK. Si pubblica con `deploy/pubblica-gioco.sh`.
- Online su `treasure.elgabroweb.it`: stanze aperte (con richiesta all'host), solo su invito, nascoste. 90 secondi per mossa, 2 minuti per rientrare, rivincita.
- **Browser**: `treasurerushgame.elgabroweb.it`, stesso gioco e stesso online.
- **Storia nell'account** (dalla 2.3): con l'accesso si salva lì e segue il giocatore su ogni dispositivo; un dispositivo alla volta, con avviso su quello che la apre per ultimo. Senza account resta sul dispositivo (scelta dell'utente). `net/story_sync.gd`.
- **Mazzi nell'account** (dalla 2.20): con l'accesso sono gli stessi su ogni dispositivo e si aggiornano da soli; eliminarne uno lo elimina ovunque. Se lo stesso mazzo cambia su due dispositivi si tengono entrambi. Se sullo stesso dispositivo entra un altro account, i mazzi del primo si mettono da parte. Nelle tendine vengono prima i mazzi del giocatore, con la linguetta "TUO", poi quelli di base (scelta dell'utente). `net/deck_sync.gd`.
- **Account** (dalla 1.4, obbligatori solo per l'online): nome utente, email, password; recupero via email, profilo con campi da mostrare o no, storico delle partite, esportazione ed eliminazione dei dati.
- **Immagine e premi** (dalla 2.21): nel profilo si sceglie l'illustrazione di una carta come immagine (dalla 3.2.3 anche le Carte Vuoto), e la Bacheca mostra i premi: Stella del Tesoro (Storia vinta) e Stella Nera, che fuma (Storia Segreta vinta). Si vedono nell'elenco delle partite, nelle richieste, nel duello online e nel profilo degli altri. Li assegna il server degli account leggendo il salvataggio della Storia, e non si perdono; finché non è conquistata, la Stella Nera in bacheca è "???". `ui/awards.gd`.
- **Bacheca divisa in Storia e Scalata** (dalla 3.1.0): 20 medaglie nuove per la Scalata (carte, raccolte complete, bustine, Token, carte sbriciolate, vittorie), con nomi nostri. Un premio nuovo si annuncia con una finestra, mai durante un duello. Accanto al nome, in classifica, nell'elenco delle partite e in duello, si vede un premio solo, scelto dal giocatore (scelte dell'utente). Carte e Token si contano in totale: spendere o sbriciolare non fa perdere niente. Passando il mouse, o tenendo premuto, si legge a cosa è dovuto. Nomi, testi e numeri si cambiano dal pannello amministratore, linguetta "Premi". `core/prizes.gd`.
- **Bustine** (dalla 3.0.0): la stessa apertura nella Storia e nella Scalata, con carica, scoppio, effetti e suoni per rarità, nomi delle rarità e carte che fluttuano (scelta dell'utente). `ui/unpack.gd`. Nell'Officina le carte tenute occupate da un mazzo hanno l'etichetta "Non sbriciolabile" con il nome del mazzo, e il suono dello sbriciolare cresce con la rarità o con i Frammenti ottenuti; dalla 3.1.1 anche creare una carta ha suoni ed effetti secondo la rarità.
- **Profilo in una finestra** (dalla 2.32): toccando un giocatore nell'elenco delle partite, in classifica, nella Ban Phase o in duello (anche sé stessi) si vedono rank, punti, vittorie, Bacheca e ciò che ha scelto di mostrare. Mai Token, Frammenti e carte (scelta dell'utente); i Token restano però nella colonna della classifica. La carta preferita si prende dall'elenco o si scrive a mano, anche per scherzo (scelta dell'utente). `ui/player_card.gd`.
- **Telefono** (dalla 1.6): schermo pieno senza bande nere, carte più grandi, menu semplificato, lettura tenendo premuto, registro e menu del duello a scomparsa. Solo in orizzontale.
- **Velocità dei duelli** (x1, x2, x4): resta salvata da una partita all'altra (dalla 2.2).
- **Clicca e conferma** (Opzioni, acceso all'inizio, anche su PC): la mossa vale dopo "Conferma", prima si può annullare.
- **15 mazzi di base** (dalla 1.9): i 4 iniziali più 11 a tema, senza Bianche né Rodolfo. Provati col simulatore: Draghi e Trucchi i più forti, Piccola Peste ed .EXE i più deboli.
- **Storia** (dalla 2.0): 15 carte di partenza, 5 bustine da cui sceglierne 10, poi 21 sfide (15 avversari e 6 boss) con una bustina a ogni vittoria. Token da 10 a 30 per entrambi, passi da 3 a 10, passo che cresce sempre più in fretta. Dalla 2.1 **chi perde ricomincia da capo** con bustine e mazzo nuovi (scelta dell'utente); resta il record, e dalla 2.19 il codice del mazzo perso, da copiare o salvare. Le Bianche escono dalle bustine solo per le ultime 10 sfide e le carte più forti un po' meno (scelta dell'utente, 2.2). Il mazzo si prepara nello stesso editor della modalità libera (`ui/story_deck.gd`), con le carte non trovate oscurate e "NEW" su quelle dell'ultima bustina; si apre sulla linguetta "NEW", in ordine di ottenimento. Le bustine iniziali si possono saltare, e tenendo premuto si aprono al doppio della velocità (dalla 2.22). Pausa anche a metà duello (`core/replay_agent.gd`). Ogni sfida ha la sua musica; "stai per perdere" parte solo a un passo dalla sconfitta e finisce quando il segnalino torna al centro, "stai per vincere" non si sente (scelta dell'utente, 2.2.2). Dalla 2.18 i testi li ha riscritti l'utente: si modificano in `expansions/testi-storia.txt` e si importano con `tools/story_texts.py`. Dettagli in `docs/wiki/Storia.md`.
- **Campagne** (dalla 2.23): "Storia" apre la scelta della campagna. Per ora "Scalata del Forte" e un "???", che dopo aver vinto la Storia Segreta diventa "Discesa sotto il Forte" e si rigioca quando si vuole. Ognuna ha il suo salvataggio. L'utente ne aggiungerà altre, anche con strutture diverse.
- **Storia Segreta** (dalla 2.14): nella caccia dopo una vittoria della Storia, finite le bustine iniziali, compare una carta tutta nera. Vale una volta sola: se la si lascia, o si perde la Segreta, bisogna vincere di nuovo la Storia normale (scelta dell'utente). Chi aveva già vinto prima della 2.14 la trova: chi la tocca affronta 10 ombre con mazzi oscuri al posto delle 21 sfide (per ora 10, scelta dell'utente). Token da 14 a 34, bustine con Nere e più Viola, niente Bianche, un dono all'ingresso con una Nera sicura. Sfondo quasi nero e canzoni sue (dalla 2.16), che nelle Opzioni compaiono solo a chi ci è già entrato. Nel gioco non è annunciata: c'è solo un indizio nel finale. Dal pannello amministratore si può aprire senza aver vinto. Tarata col simulatore: 98% la prima ombra, circa 55% l'ultima, tutte di fila una volta su 14. `docs/wiki/Storia.md`.
- **Lo sfondo racconta la partita** (dalla 1.9): oro, luce e pulviscolo se vinci, nero e rosso che pulsa se perdi, tanto più quanto il segnalino è vicino alla fine (`mood` in `shaders/nebula.gdshader`). Dalla 2.28 con una Nera in campo si fa buio e malvagio, appena un po' nella Scalata, mai quando uno dei due sta per vincere (scelta dell'utente).
- **Numero del turno** sul tavolo, sopra "VINCI TU" (dalla 2.10.2): serve a CronJob, che conta i turni pari.
- **Verso degli scontri** (dalla 1.8): frecce dorate tra gli slot per tutto il turno e, dopo i posizionamenti, una scia che numera gli slot 1-2-3.
- **Chat** nelle partite online, non salvata, con il tasto per silenziare.
- **Tutorial** (dalla 2.5): "Gioca il tutorial" nel menu e in "Come si gioca", proposto da solo al primissimo avvio; il pulsante resta illuminato finché non si finiscono le lezioni su quel dispositivo (dalla 2.25, `shaders/beckon.gdshader`). Partita vera ma preparata, con fumetti che indicano cosa toccare (niente voce, scelta dell'utente). Cinque turni guidati, poi si finisce da soli contro l'IA facile. `ui/tutorial.gd`.
- **Pannello amministratore** (dalla 2.6): prova di ogni sfida della Storia, valori di avversari, bustine e singole carte per ogni fase; dalla 2.29 anche tutti i testi e la carta di ogni sfida ("Testuale"). Dal sito (`/admin/`) e dalle Opzioni. La password del gioco installato vale solo su quel dispositivo; pubblicare per tutti chiede quella scelta sulla VPS con `sudo treasure-admin`. `docs/wiki/Amministratore.md`.
- **Giocatori** nel pannello amministratore (dalla 2.26): utenti registrati, ospiti riconosciuti dall'IP e storico di tutte le partite. Dalla 2.30 "Modifica" cambia rank, Token, carte e premi di un giocatore, per le prove, e si può annullare. Dalla 3.2.0 "Vedi profilo" mostra tutto, anche le parti nascoste, e "Impersona" fa entrare nel gioco al posto del giocatore per 2 ore al massimo, senza poter toccare password ed email. Dalla scheda si azzerano Scalata e premi di uno solo, per le prove. Gli IP si cancellano dopo 90 giorni (scelta nostra, per la privacy).
- **Copie del database** (dalla 3.2.0): una ogni volta che si entra nel pannello con la password del server, non a ogni operazione; ne restano 5 (scelta dell'utente). Si rimettono con `sudo treasure-copie` sulla VPS.
- **Tempo di un turno** (Scalata dalla 3.2.0, stanze online dalla 3.2.1, con due valori separati): 5 minuti in tutto per un turno, poi si perde a tavolino, con un avviso a metà e a un quarto (scelte dell'utente). Resta il limite di 90 secondi per ogni scelta. Dopo i ban 2 minuti per il mazzo, prima era 1. Si regolano dal pannello.
- **Caratteri** (dalla 3.2.0): i testi sono importati come MSDF, perché in una finestra diversa da 1920x1080 le lettere perdevano l'ultima riga di pixel. Il carattere dei titoli no: con quel metodo si sgrana. Si cambia nei file `.import` di `assets/fonts/`.
- **Officina** (dalla 3.2.0): i Frammenti entrano in un portale quando si sbriciola e ne escono quando si crea (scelta dell'utente).
- **Patte**: solo al turno 60 con il segnalino al centro. Si mostrano solo a chi ne ha avuta una.
- **Entra con Google** (dalla 2.27): si sceglie solo il nome utente. Si chiede a Google solo l'email. Se l'email è già di un account del gioco si collega a quello, ma solo se è confermata da entrambe le parti (scelta dell'utente). Il tasto compare dopo `sudo treasure-google` sulla VPS.
- **Regole della comunità** (dalla 2.27): per creare un account si accettano i termini e si dichiara di avere 14 anni o il permesso di un genitore. Parole vietate rifiutate nei nomi e coperte nella chat, con elenco nel pannello amministratore, da cui si eliminano anche gli account. Dalla 2.28 il controllo vale per tutto ciò che un giocatore scrive, anche città e nomi dei mazzi (scelta dell'utente).
- **Come si gioca**: regole nel menu e nelle Opzioni. Dalla 2.29 senza il rimando al video (scelta dell'utente).
- **Documentazione**: `README.md` è la panoramica, `docs/wiki/` il dettaglio di ogni file (copiato nella wiki di GitHub con `deploy/pubblica-wiki.sh`), pensato anche per chi vuole fare altri giochi di carte.
- **Editor di carte** (30 dicembre 2026): programma separato, solo per il PC dell'utente, in `../treasure-rush-card-editor` (vedi il suo `LEGGIMI.md`); archivio in `Documenti/Treasure Rush Editor`. Esporta `export/NN_COLORE.webp` e `.json`. Il formato è quello di `expansions/LEGGIMI.md`: l'utente copia i file in `expansions/nome-espansione/`. Quando la carta entra nel gioco, nell'editor lo stato della carta va messo su "Nel gioco".
- Windows (`build/TreasureRush-Windows.zip`) e Android (`build/android/TreasureRush.apk`, versione 3.2.3), che giocano insieme.

## Decisioni dell'utente
- **Crediti** (dalla 3.2.2): si dice apertamente chi ha fatto cosa (scelta dell'utente). Di elgabro: progetto, regole, meccaniche, idee di carte ed effetti, nomi, testi e impaginazione delle carte, testi della Storia. Illustrazioni con GPT, canzoni con Suno, codice con Claude. Sta in `ui/credits.gd`, `web/crediti.html`, README, LEGGIMI e `LICENZA-MATERIALI.md`: se cambia qualcosa si aggiornano insieme.
- Codice con licenza MIT (`LICENSE`); illustrazioni, canzoni, nomi e testi delle carte esclusi (`LICENZA-MATERIALI.md`).
- Il progetto è un proof of concept: illustrazioni e canzoni attuali sono provvisorie e verranno sostituite più avanti.
- Il passo del segnalino aumenta di 1 ogni 10 turni.
- Oltre 10 Token si mostra "18 × gemma" invece delle singole gemme.
- Il Delfino chiede se riordinare le proprie carte, quelle avversarie o nessuna.
- Music Danger tolta. Gli effetti sonori sintetizzati restano.
- Una sola copia per ogni carta Bianca.
- Rodolfo fa perdere 10 Token (dalla 2.15, prima 3): ora è pensato per essere giocato, e si trova anche nella Storia.
- Vyxion avanza il segnalino di 1, come sulla carta stampata (dalla 1.7.2; prima era 2 per errore nei dati).
- Il Macellaio perde per sempre i Token aggiuntivi che spende (dalla 2.6.1): alto rischio, alto guadagno. Il costo base si recupera.
- Carta stampata e dati coincidono dalla 2.17 (valori scelti dall'utente): Guntrox vale 6, Pinzimonio Esasperato 7, Fabbricante di Maschere costa 3, Gleech .EXE costa 3 e vale 4, Zerakiel costa 10.
- Una Letterale Papera costa 8: era sbagliata l'immagine, che diceva 5 (corretta nella 2.6.1).
- Meelena può sostituire le altre carte, ma il suo scontro frontale deve sempre farlo lei (dalla 2.2.5): due Meelena non si coprono più a vicenda. Se perde il suo scontro, il segnalino avanza per l'avversario (confermato dall'utente).
- Niente potenziamenti da comprare (Shop).
- Formicidae, Fisk e il Canguro scelgono le carte sul tavolo, come il Delfino. Anche il Guardiano della Soglia sceglie lo slot sul tavolo (dalla 2.2.3), e il Serpente del Sogno la carta da trasformare (dalla 2.20.1).
- Le carte nuove arrivano in `expansions/` (immagini, `.json`, regole in `.md`), una cartella per espansione. Le specifiche sono in `expansions/LEGGIMI.md`, ancora in rifinitura. Il contenuto resta fuori da git, perché il repository è pubblico.
- Prima espansione (2.8): Commodoro Pomodoro `37_BLUE`, Ad Block .exe `37_RED`, Don Sbrocco `04_WHITE`. Interpretazioni in `docs/REGOLE.md`.
- Dalla 2.9 Master K `37_GREEN` e le regole del colore **Viola** (`PURPLE`, `P` nei codici dei mazzi): fuori dai vantaggi, non cambia mai colore. La prima è Pinzimonio Edulcorato `01_PURPLE` (2.9.2), che conta come Pinzimonio. Dalla 2.10 altre cinque, da `02_PURPLE` a `06_PURPLE`. Dalla 2.11 Bughunter .exe `07_PURPLE`. Dalla 2.15 Goblin Franchino `08_PURPLE` e Goblin Francone `09_PURPLE`, che si gioca sopra Franchino già scoperto: è l'unica carta che può andare in uno slot occupato (scelte dell'utente). Lupa Effimera conta come "Lupo" e Adgjar costa 11 (scelte dell'utente, 2.10.1).
- Dalla 2.12 il colore **Nero** (`BLACK`, `K` nei codici dei mazzi): finché è in campo tutte le carte contano come Viola. Una copia per carta, e nella Storia esce solo per le ultime 10 sfide, come le Bianche. La prima è il Mietitore `01_BLACK`: elimina fuori dalla partita, il sacrificio è prima degli scontri e può colpire anche sé stesso ma non le Vuoto (scelte dell'utente).
- Dalla 2.13 altre quattro Nere, da `02_BLACK` a `05_BLACK`. Tutte le Nere sono Segrete (scelta dell'utente, 2.13.1). Interpretazioni in `docs/REGOLE.md`, **da confermare con l'utente**: Compagna di morte fa spendere i Token (non perderli), Vakoou annulla anche Vaelor, Snatcher non ferma gli attacchi su slot vuoto.
- Ad Block .exe è Effimera ed esce dalla partita dopo aver vinto lo scontro, dalla 2.9.1 (scelta dell'utente: era troppo forte).
- Rework delle carte e carte nuove si fanno dopo il simulatore. In futuro il gioco dovrebbe diventare una campagna.
- Le vecchie musiche di Yu-Gi-Oh! Forbidden Memories (`assets/audio/music/`) non si usano più: restano solo sul PC dell'utente, fuori da git e dalle build.
- Dopo un tema di battaglia non parte mai la sua variante. Musica di tensione ("stai per vincere/perdere") sotto il 35% dei passi rimanenti; quando scatta resta finché non scatta l'altra. All'utente piacciono molto e vuole sentirle spesso.

## Cose in sospeso
Da verificare:
- Email dei codici: la casella è `treasurerush@elgabroweb.it`. Provare il recupero della password con un indirizzo vero.
- Gioco nel browser su un telefono vero e su Safari/iPhone (provato in Chrome sul PC, anche simulando un telefono).
- **Vista 3D su un telefono vero**: provata solo sul PC in modalità telefono. Guardare la fluidità.
- **Android su un telefono vero**: non risulta ancora provato. Guardare fluidità, leggibilità, audio. La schermata online nuova è stata provata solo in modalità telefono sul PC (`-- --touch`).
- **Su un telefono vero** anche: Opzioni, effetti spenti e aggiornamento dell'APK.
- "Chiedi di giocare" in un test non è partito una volta, mentre altre stanze si aprivano e chiudevano. Non si è ripetuto in 6 prove: causa sconosciuta.

- **Scalata con giocatori veri**: punti, Token e prezzi sono una prima stima fatta con una simulazione. Vanno guardati dopo un po' di partite.

Domande senza risposta dell'utente:
- 15 carte costano più dei 10 Token iniziali e quasi non si giocano: sono pensate per avere più Token?
- Serpente del Sogno: la carta dice "per questa partita", il gioco lo applica per un round. Qual è giusto?
- Djiin-Tech .EXE chiede "Esprimi un desiderio?" ma non ha effetto: cosa deve fare?
- Quali sono le liste ufficiali dei mazzi archetipo? Quelle in `data/decks.json` sono inventate.
- L'aumento del passo vale anche per l'effetto di Vyxion? Per ora sì.
- Ordine degli effetti: il video dice "prima la carta con il Valore più alto, a parità quella che costa di più". Il gioco usa copie, spostamenti, poi il resto a partire da chi comincia il turno. Va cambiato?

Proposte non ancora decise:
- Attacchi personalizzati carta per carta (idea dell'utente, da fare più avanti): descrizioni e gruppi in `expansions/DA-FARE-attacchi.md`.
- Guardare le partite in corso, senza rivelare le carte coperte.
- Effetto cosmico anche quando Olam'Akhel batte una carta.
- Passaggi "Annulla blocco" di Windows nel LEGGIMI.

Prima di pubblicare davvero il gioco: controllare che il piano Suno con cui sono state create le canzoni permetta l'uso commerciale. Firma e avvisi (controllato il 1 gennaio 2027; l'utente non vuole spendere):
- Windows: l'unica strada gratuita è il Microsoft Store con un pacchetto MSIX, che Microsoft firma da sola (registrazione gratuita). Lo zip su GitHub continuerebbe a mostrare l'avviso. SignPath è gratis solo per progetti tutti open source, e qui illustrazioni e canzoni non lo sono. Nello Store l'aggiornamento automatico del gioco andrebbe spento.
- Android: nel 2027 Google estende a tutti i paesi la verifica degli sviluppatori, anche per gli APK scaricati fuori dal Play Store. L'account gratuito vale per pochi dispositivi, quello completo costa 25 dollari una volta sola. Senza, chi installa deve attivare una procedura con 24 ore di attesa. Il browser non è toccato.

Osservazione dalle simulazioni: tra mazzi di un solo colore, chi ha il vantaggio vince l'88-100% delle partite.

## L'utente sta imparando il codice
Vuole capire la logica degli effetti. Metodo: un concetto per volta, un esempio, poi una domanda a cui risponde cercando nel codice. Dare la soluzione completa solo se la chiede.

Punto a cui siamo arrivati: spiegato il giro di **Judas** (`23_BLUE`: rivelazione → `fight` → `compare` → `value` → `Effects.value`, 5 + 10 per una Verde in campo + 10 di vantaggio = 25).

**Domanda aperta, a cui non ha ancora risposto:** turno 1, scontri da sinistra. La sua Verde nello slot 1 perde prima che tocchi a Judas nello slot 2. Judas vale ancora 25 o 15, e perché? Da cercare in `fight()`, `field()` e `_cleanup()` di `core/duel.gd`. Non anticipare la risposta.
