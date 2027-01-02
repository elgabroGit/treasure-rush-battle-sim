# La Scalata

La modalità classificata: si parte da Bronzo I con un mazzo semplice, si vincono punti e Token, si conquistano carte nuove. Serve un account.

## Chi fa cosa

| File | Compito |
|---|---|
| [account/ladder.py](../../account/ladder.py) | Tutti i conti: punti, Token, carte possedute, bustine, negozio, Officina, classifica, bot, regole dell'amministratore |
| [net/server.gd](../../net/server.gd) | Coda, ricerca dell'avversario, Card Ban Phase, duello (anche contro i bot), risultato |
| [ui/ladder.gd](../../ui/ladder.gd) | Le schermate: Gioca, Mazzi, Bustine e negozio, Classifica, Guida |
| [ui/ladder_forge.gd](../../ui/ladder_forge.gd) | Officina: sbriciola e crea carte |
| [ui/ladder_deck.gd](../../ui/ladder_deck.gd) | Editor con le sole carte possedute, usato anche dopo i ban |
| [ui/ladder_prep.gd](../../ui/ladder_prep.gd) | Scelta del ban e ritocco del mazzo |
| [ui/admin_ladder.gd](../../ui/admin_ladder.gd) | La linguetta "Scalata" del pannello amministratore |
| [data/ladder.json](../../data/ladder.json) | Mazzi di partenza, mazzi dei bot, carte bannabili. Si rifà con `python tools/make_ladder.py` |
| [shaders/rank.gdshader](../../shaders/rank.gdshader) | Lo stemma di ogni rank |

**L'idea più importante:** il gioco chiede e mostra, non decide mai. Un gioco modificato può dire "ho 1000 Token", ma nessuno gli crede: il numero vero sta nel database, e il server di gioco riceve il mazzo e le carte possedute dal server degli account, non dal giocatore.

## Rank e punti

Cinque divisioni (Bronzo, Argento, Oro, Platino, Maestro), tre gradini ciascuna, 100 punti per gradino. Il rank non si salva: si ricava dai punti (`P.rank_name`), come i Valori delle carte nel motore.

- Vittoria: +25. Sconfitta: -10 a Bronzo, 3 in più a ogni divisione (-22 a Maestro).
- Battere chi sta più in alto vale fino a 8 punti in più, perdere contro di lui costa fino a 8 in meno. E viceversa.
- Sotto zero non si scende.

La linguetta "Guida" mostra i cinque stemmi completi e spiega tutto; si apre anche dalla scelta del primo mazzo. Punti e prezzi li legge dal server (`numbers`), quindi restano giusti se l'amministratore li cambia. Se cambiano le regole vanno rivisti i testi di `_guide()` in `ui/ladder.gd`.

Nella Bacheca del profilo ci sono gli stemmi raggiunti (`_ranks()` in `ui/account.gd`), che non si perdono scendendo. Il rank più alto viene da `best`; le date (`reached`) non sono salvate: il server le ricava ripercorrendo i duelli giocati.

### I premi della Scalata

Venti medaglie nella Bacheca. Il metallo dice quanto è difficile, il simbolo che cosa premia (`shaders/badge.gdshader`).

| Cosa si conta | Colonna | Premi a |
|---|---|---|
| Carte ottenute | `gained` | 100, 200, 300 |
| Raccolta completa, una copia di ogni carta non bannata | dalle carte | Non Comune, Rara, Segreta |
| Bustine aperte | `packs` | 5, 10, 25, 60, 100 |
| Token ottenuti | `earned` | 30, 100, 1000 |
| Carte sbriciolate | `crushed` | 5, 10, 25, 100 |
| Vittorie | `won` | 10 |
| Vittorie entro il turno 1 (il numero si cambia dal pannello), non per abbandono | `quick` | 1 |

**Il premio finale**, "The Winner Takes it All" (`winner`), va a chi ha tutto il resto della Bacheca: le due stelle della Storia, le venti medaglie e uno stemma per ogni divisione, cioè un record almeno a Maestro I. Lo conta `crown()` in `account/ladder.py`, e lo assegna `give()` in `account/server.py` insieme all'ultimo premio che mancava. Un premio aggiunto in futuro entra nel conto da solo; chi ha già il premio finale lo tiene. Dal pannello si può dare o togliere a mano. Il disegno è `shaders/singularity.gdshader`.

Con 5 passi vincere al turno 1 è quasi impossibile: tre scontri vinti ne danno 3.

Questi numeri salgono soltanto: `climber_count()` somma ciò che è arrivato dall'ultima lettura, quindi spendere e sbriciolare non tolgono niente. Per chi giocava prima della 3.1, carte e Token sono stati ricavati dalla raccolta e dai duelli; bustine e carte sbriciolate partono da zero, perché non venivano contate.

### Lo spettacolo

- **Lo sfondo ha il colore del proprio rank**, in tutte le pagine e in duello: `sky()` di `ui/awards.gd` passa due colori a `nebula.gdshader`. A Maestro scorre tutto l'arcobaleno. Il segnalino lo schiarisce e lo scurisce ancora, ma meno che negli altri modi.
- **Musica:** momenti `ranked_...` di `ui/playlist.gd`. In duello conta il proprio rank, come per lo sfondo. Il motivo `ranked_up` suona in `_show_result()` solo quando cambia la divisione (per esempio da Argento III a Oro I), non a ogni gradino.
- **Scritte:** `Style.fancy` (`shaders/letters.gdshader`), metallo del colore scelto con un riflesso. Le Segrete cambiano colore.
- **Bustina:** fluttua nel negozio (`drift` di `ui/card_view.gd`), poi si apre con `ui/unpack.gd`, come nella Storia.
- **Officina:** la carta brucia e i pezzi volano nel contatore (`Fx.shards`); creando, fanno la strada al contrario.
- **Suoni dell'Officina:** `grade()` di `ui/ladder_forge.gd` dà un livello da 0 a 3. Conta la carta più rara, oppure i Frammenti ottenuti: se bastano per creare una Rara valgono come una Rara.
- **Creare una carta:** `_forge()` nello stesso file. Suoni (`FORGE`), luci e particelle crescono con la rarità; per una Segreta c'è anche la scritta a tutto schermo.
- **Carte occupate:** se un mazzo usa tutte le copie, sulla carta compare "Non sbriciolabile" con il nome del mazzo (`holders()`, `show_note` di `ui/card_view.gd`).
- **Risultato:** `_show_result()` mostra timbro, raggi, coriandoli e punti che si contano. In duello si vedono immagine, premi e rank di entrambi.

## Token

- Si parte con 10. Una vittoria ne dà 4, una sconfitta ne toglie 2, ma i primi 10 non si perdono e non si spendono mai.
- Si gioca con i propri, al massimo 30. Oltre, sono riserva per gli acquisti.
- In duello il vantaggio è al massimo di 5: 30 contro 12 diventa 17 contro 12 (`P.fair_tokens`).
- Tutto ciò che supera 10 si può spendere, ma spendendolo si entra in partita con meno Token.

Con metà partite vinte si apre una bustina ogni 5 o 6 duelli. Per rifare la stima: `python account/test_ladder.py economia`.

## Carte

Si comincia con 30 carte: un mazzo da 25 e 5 Comuni. I tre mazzi hanno un colore principale (Blu, Rosso o Verde) con 15 carte, e 10 Comuni degli altri due.

Un mazzo di un solo colore perde 99 volte su 100 contro il colore che lo batte. Le 10 carte sono state scelte col simulatore: tra i tre mazzi nuovi, con l'IA normale, si vince tra il 43 e il 57%. Con un giocatore forte il caso peggiore è circa 2 su 3. Stanno in `START` di `tools/make_ladder.py`.

Poi:

- **Bustina** (6 Token): 5 carte. Per ognuna si estrae prima la rarità (60% Comune, 30% Non Comune, 8,5% Rara, 1,5% Segreta), poi la carta.
- **Negozio**: 6 carte, uguali per tutti, cambiate ogni giorno. Il numero del giorno fa da seme del caso, quindi non c'è niente da salvare.
- **Officina**: una carta sbriciolata dà Frammenti, con i Frammenti se ne crea un'altra. Creare costa cinque volte quanto rende sbriciolare. Le copie usate in un mazzo non si possono sbriciolare.

Due richieste insieme non possono spendere gli stessi Token: `climber(write=True)` prende il posto in scrittura nel database **prima** di leggere quanti ce ne sono.

## Trovare un avversario

1. Il gioco manda `ladder` con il biglietto dell'account. Il server chiede agli account punti, Token, mazzo e carte (`ladder_enter`).
2. Chi aspetta finisce in `seekers`. Due persone si incontrano se sono nella stessa divisione o distano al massimo 200 punti, e non si sono appena affrontate.
3. Dopo 15 secondi senza nessuno, `_call_bot()` chiede un avversario finto.

L'amministratore può **spegnere i bot** (`bots` in `NUMBERS`). Allora `ladder_bot` risponde `off`, e il server lo richiede ogni 15 secondi: così vale anche per chi sta già cercando, in un verso e nell'altro. Il messaggio `seeking` porta `bots`, e il gioco scrive che si aspettano solo giocatori umani. Le regole degli incontri restano le stesse: livello vicino, e lo stesso avversario non torna prima di 10 minuti.

### I bot

Nome inventato (mai quello di un giocatore vero), un segno "BOT", punti e Token vicini ai tuoi. Nella classifica non ci sono.

| Divisione | Computer |
|---|---|
| Bronzo | Normale, Facile 1 volta su 10 |
| Argento | Normale |
| Oro | Normale o Spietata |
| Platino | Spietata |
| Maestro | Cheater |

Il mazzo viene dai gruppi di `ladder.json`, sempre più forti, oppure è quello scelto da un giocatore vero dello stesso rank, che abbia vinto almeno un duello. Quante volte lo decide l'amministratore (`bot_decks` in `NUMBERS`, da "Mai" a "Sempre", di base 50%). Il nome del giocatore non si dice. Se nel rank non c'è nessun altro, si torna ai mazzi di `ladder.json`.

### Le ricette più forti

Alla fine di ogni duello il server di gioco manda anche il mazzo di ognuno (`deck`, e `foe_deck` per il bot): quello scelto, prima dei ban e dei prestiti di quel duello. `ladder_played()` conta vinte e perse in `ladder_decks`, divise per rank, e a parte quelle contro persone.

`ladder_recipes()` mette insieme i mazzi che differiscono al massimo di 3 carte (`NEAR_DECK`) e li ordina con il **limite di Wilson**: non la percentuale di vittorie, ma il minimo di cui ci si può fidare. Così 9 su 10 sta davanti a 1 su 1. Le vede solo l'amministratore, in [ui/admin_recipes.gd](../../ui/admin_recipes.gd).

Nel server un bot è `Bot`, un `Player` che invece di chiedere al gioco chiede all'[IA](Agenti-e-IA.md). Il motore non nota la differenza: le domande sono le stesse quattro. L'IA che ragiona si ferma ogni 9 millesimi di secondo (`breath`), così le altre partite vanno avanti.

## Card Ban Phase

Prima del duello la stanza passa per due fasi (`Room.phase`):

1. **`ban`, di solito 30 secondi.** Ognuno sceglie, senza vedere la scelta dell'altro, una carta dalla lista delle più forti. Si può anche non bannare.
2. **`edit`, di solito 2 minuti.** I ban si scoprono e valgono **per tutti e due**. Le carte bannate escono dal mazzo, i buchi si riempiono con altre carte possedute (`P.ladder_repair`) e si può ritoccare tutto. Il mazzo salvato non cambia. Se le carte possedute non bastano per arrivare a 25, `P.ladder_loans` ne presta di Comuni, Non Comuni e Rare: valgono solo per quel duello e non entrano nella raccolta. Un avviso, "Attenzione", le mostra prima dell'editor (`_loan_page` in `ui/ladder_prep.gd`).

I due tempi si cambiano dal pannello amministratore (`ban_secs`, `edit_secs`). Se il tempo scade il duello parte comunque con il mazzo sistemato dal server. Uscire durante queste fasi è una sconfitta. Chi perde la linea rientra come in un duello normale.

### La linguetta "SUB"

Le carte entrate al posto di quelle bannate hanno una linguetta rossa "SUB" (`_flag` in `ui/deck_editor.gd`, la stessa di "NEW" nella Storia). Nella Card Ban Phase si trovano confrontando il mazzo ricevuto con quello portato (`brought` in `net/client.gd`). Nei mazzi cambiati dalla ban list permanente resta finché il mazzo non viene salvato o si chiude il gioco (`climb_subs` in `ui/main.gd`).

## Il tempo di un turno

Nei duelli online ogni scelta ha 90 secondi, ma un turno ne ha molte. Per questo c'è anche un limite per il turno intero: 5 minuti, da cambiare nel pannello (`turn_min`). Le stanze online libere ne hanno uno loro (`free_min`), che il server di gioco riceve insieme al biglietto di chi entra.

- L'orologio scorre solo quando tocca a te, e riparte a ogni turno.
- Si vede sul tavolo, sotto il ritratto di chi sta scegliendo: il tuo o quello dell'avversario (messaggio `clock`). I bot non hanno un limite, quindi sotto di loro non compare.
- A metà e a un quarto del tempo compare un avviso (`_turn_tick` in `ui/duel_screen.gd`). A zero si perde a tavolino.
- Il server tiene il suo conto (`Player.slow` in `net/server.gd`), con 30 secondi di margine per le animazioni. Chi stacca la linea non ferma questo orologio.

## Le regole dell'amministratore

Dal [pannello](Amministratore.md), linguetta "Scalata", con la password scelta sulla VPS:

- **Ban list permanente** (diversa dalla lista della Card Ban Phase, qui sotto): casella "Permanente" su ogni carta, ed elenco in alto (un clic le riammette). Una bannata non esce, non si vende e non entra in nessun mazzo. Nell'Officina però si crea, per la raccolta: lì non ci sono limiti di copie, valgono solo nei mazzi. Resta di chi ce l'ha, e si può sbriciolare. All'inizio c'è solo Olam'Akhel (`BANNED` in `ladder.py`).
- **Copie permesse** delle altre carte, da 3 a 1.
- **Lista della Card Ban Phase**: quali carte si possono bannare prima di un duello. All'inizio sono le 20 più forti secondo le simulazioni e le Bianche non già bannate.
- Quali carte stanno nelle bustine e nel negozio.
- Probabilità, prezzi, Frammenti, punti e Token.

Si salvano solo le differenze dai valori normali, e ogni pubblicazione resta nel database: "Annulla pubblicazione" torna a quella di prima.

### Se una bannata era in un mazzo

Ci pensa `ladder_fix` in `ladder.py`, la prima volta che il giocatore apre la Scalata o cerca un duello. Ogni carta tolta viene sostituita (`stand_in`):

1. con una carta che il giocatore possiede, dello stesso colore e di costo vicino, se c'è;
2. altrimenti con una Comune in regalo, che resta nella sua raccolta.

Cosa è cambiato resta in `ladder_notes`: il gioco lo racconta in una finestra, e il mazzo ha una riga dorata finché non lo si apre. Vale anche quando si riducono le copie permesse. Riammettere una carta non la rimette nei mazzi. Chi manda un mazzo con una bannata, con una versione vecchia del gioco, la vede sostituita ma senza regali: così non si possono accumulare carte.

## Le prove

| Prova | Cosa guarda |
|---|---|
| `account/test_ladder.py` | Conti, acquisti insieme, regole, bot, risultati doppi |
| `tests/ladder_bots_ui.gd` | Bot spenti e riaccesi durante una ricerca, e cosa legge chi aspetta |
| `tests/ladder_test.gd` | Coda, ban, riconnessione, duelli tra persone e con un bot |
| `tests/ladder_ui.gd` | Tutte le schermate, su PC e telefono |
