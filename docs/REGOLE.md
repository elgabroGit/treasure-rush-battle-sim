# Regole applicate dal simulatore

Base: regolamento del gioco fisico (agosto 2026) e dati delle carte in `data/cards.json`.
Dove le fonti tacciono o si contraddicono, qui c'è la scelta fatta.

## Scelte modificabili dal menu
| Regola | Default | Alternativa |
|---|---|---|
| Passi del segnalino per vincere | 3 | 2, 4, 5 |
| Aumento del passo | +1 ogni 10 turni (vale per ogni movimento, Vyxion compreso) | ogni 5 turni, mai |
| Vantaggio di colore | Valore + costo stampato | Valore raddoppiato |
| Mostro senza nessuno di fronte | muove il segnalino di 1 | non succede nulla |
| Token iniziali | 10 | 15, 20, 30 |

La **Modalità esperto** (solo contro l'IA) lascia liberi questi numeri e altri: Token diversi per i due giocatori, passi per scontro vinto, carte in mano, Carte Vuoto, limite di turni, numero della partita.

## Scelte fisse
- Mazzo: massimo 3 copie per carta, 1 per ogni Bianca o Nera. Online da 25 a 60 carte.
- Chi vince uno scontro porta il segnalino verso la propria vittoria.
- Si pesca fino a 6 carte, con quante Carte Vuoto si vuole. Le Vuoto usate sono perse per la partita.
- Chi posiziona per primo si alterna ogni turno. Il costo si paga al posizionamento; il totale speso dall'avversario si vede alla rivelazione.
- Una carta sconfitta resta attiva fino a fine turno, poi va negli scarti.
- Una Vuoto che ha combattuto viene rimossa sempre, anche se vince o pareggia.
- Il Bianco ha vantaggio su tutti i colori, non vince in automatico. Le Vuoto non hanno colore.
- Viola: non dà e non subisce vantaggi, nemmeno con le Bianche. Non cambia mai colore, salvo un effetto che nomini proprio le Viola. Gli altri effetti sul Valore valgono normalmente. Fino a 3 copie per carta.
- Nero: finché una Nera scoperta è in campo, da qualsiasi lato, tutte le carte contano come Viola. Nessun vantaggio, e chi conta le carte di un colore non ne trova. È una regola del colore, non un effetto: Vaelor non la annulla.
- Ordine di rivelazione: copie (Bastardo), spostamenti (Formicidae, Delfino, Fisk, Canguro), poi il resto. L'annullamento di Vaelor vale sempre, ma non ferma gli spostamenti già avvenuti.
- "In campo" vale per entrambi i lati, "dal tuo lato" solo per il proprio.
- Se una carta passa di lato combatte per il nuovo lato, ma torna negli scarti del proprietario.
- Al limite di 60 turni vince chi ha il segnalino dalla propria parte. Se è esattamente al centro è patta: è l'unico modo di pareggiare.

## Interpretazioni di singole carte
- **Formicidae**: si attiva solo alla rivelazione. Lo scambio è uno solo.
- **Formicidae, Fisk, Canguro**: le due carte si scelgono cliccandole sul tavolo. **Serpente del Sogno**: anche la carta da trasformare in Vuoto.
- **Delfino Tattico Nucleare**: riordina le proprie carte oppure quelle avversarie, non entrambe; si può usare anche uno slot libero, non uno bloccato.
- **Judas, Xenivorn**: non contano sé stessi. **Pinzimonio Ultraistinto, Grumsh**: sì.
- **Cat of Cthulhu**: sceglie le prossime 3 pescate.
- **Kida Tanaka**: l'esito dello scontro è invertito, il pareggio resta pareggio.
- **Principessa Lyra**: gli scarti recuperati tornano nel mazzo.
- **Canocchiacentauro**: prima lo scontro di fronte, poi gli altri nemici ancora in piedi.
- **Meelena**: se perde al posto di un'altra carta, nessuna delle due viene scartata. Il suo scontro frontale deve sempre farlo lei: un'altra Meelena non può sostituirla. Se lo perde vale come per ogni altra carta: viene scartata e il segnalino avanza per l'avversario.
- **Piparguta**: riprende fino a 3 Carte Vuoto **già usate**, senza superare 5 nella pila. Quelle giocate nello stesso turno non contano: combattono dopo.
- **Il Macellaio**: i Token aggiuntivi sono persi per tutta la partita e non tornano con il recupero. Il suo costo normale (4) si recupera come sempre.
- **Commodoro Pomodoro**: parte alla rivelazione e vale per quel turno, lui compreso, anche se viene sconfitto. Riguarda anche le Blu avversarie: tra due Blu decide il Valore. Vaelor lo annulla.
- **Master K**: si decide alla rivelazione, prima degli scontri, e si può rifiutare. Colpisce una carta avversaria scoperta che non ha di fronte, anche una Vuoto o una già in campo. Lo scarto non è una sconfitta: il segnalino non si muove e la Vendetta non parte. I due slot restano vuoti, quindi chi era di fronte colpisce uno slot scoperto. Vaelor lo annulla.
- **Adgjar**: chi affronta una carta accanto a lui non riceve il vantaggio di colore, nemmeno se è Bianco. Le carte protette danno ancora il proprio. Vaelor lo annulla.
- **Lupa Effimera**: riprende un "Lupo" dagli scarti solo se perde, non in parità. Si può rifiutare. Un Lupo sconfitto nello stesso turno non è ancora negli scarti. Anche lei conta come "Lupo" e ne riceve i bonus.
- **Ispettore Goblin**: chi ha già 6 o più non cambia. I bonus e il vantaggio si aggiungono dopo.
- **Cuoco di Atelassyan**: vale per tutto il suo lato, non per sé. Due Cuochi si aiutano a vicenda.
- **CronJob .EXE**: conta il numero del turno della partita (2, 4, 6...).
- **Bughunter .exe**: Supremazia a tutte le carte del suo lato che costano più di quanto valgono, lui compreso, ma non alle Carte Vuoto. Contano Costo e Valore stampati, non bonus e sconti. Vaelor lo annulla. Kida, che inverte l'esito, con la Supremazia perde.
- **Mietitore**: alla rivelazione tutte le altre carte in campo escono dalla partita, Vuoto comprese. Ogni turno, dopo le rivelazioni e prima degli scontri (anche in quello in cui entra), può eliminare una propria carta non Vuoto, anche sé stesso: esce dalla partita e il segnalino avanza di un passo. Lo slot resta scoperto. Perde 3 Valore all'inizio di ogni turno dopo il primo: 15, 12, 9, 6, 3, poi esce dalla partita. Contano solo il suo Valore e le sue perdite, non i bonus delle altre carte. Con Vaelor di fronte non elimina e non perde Valore.
- **Goblin Franchino**: ha Supremazia se c'è **un'altra** carta del suo lato con Valore 3 o meno. Conta il Valore che si vede sul tavolo in quel momento, bonus compresi. Le Carte Vuoto non contano.
- **Goblin Francone**: per 5 Token si gioca **sopra** un proprio Goblin Franchino già scoperto (cioè in campo da un turno prima): Franchino va negli scarti e Francone, coperto, prende il suo posto. Funziona anche a campo pieno. In uno slot libero costa 31. Con Vakoou in campo lo sconto non vale.
- **Rodolfo**: dalla 2.15 fa perdere per sempre 10 Token (prima 3), oltre a costarne 1. Prima i disponibili, poi quelli spesi. Chi ne ha meno di 10 li perde tutti, ma può giocarlo.
- **Compagna di morte**: alla rivelazione l'avversario consuma i Token che gli restano, tranne uno, e lei ottiene quel numero come Valore, che non cambia più. I Token sono spesi, non persi: tornano col recupero normale.
- **Zjerdonich**: mentre è in campo perde 1 Valore per ogni carta sconfitta, dei due lati e Vuoto comprese, e non lo recupera. Vale subito, anche a metà turno. Le carte eliminate o scartate da un effetto non sono sconfitte. A 0 resta in campo.
- **Snatcher**: ogni turno, dopo le rivelazioni e prima degli scontri (anche in quello in cui entra), può annullare uno scontro tra due carte, anche il suo. In quello slot non succede niente per tutto il turno. Poi può eliminare dalla partita la propria carta che doveva combattere, Vuoto comprese: il segnalino non avanza e chi era di fronte non colpisce lo slot scoperto. Un attacco su uno slot già vuoto non è uno scontro e non si può annullare.
- **Vakoou**: finché è scoperto in campo annulla gli effetti di tutte le altre carte, dei due lati, compresi Vaelor, la Vendetta e gli effetti "quando si rivela" delle carte girate nello stesso turno. I Valori stampati restano, e resta ciò che è già successo (bonus ottenuti, slot bloccati). Le Effimere escono comunque dalla partita. La regola del colore Nero continua a valere.
- **Ad Block .exe**: se vince il proprio scontro, nel turno dopo l'avversario non può usare gli slot rimasti liberi. Le carte già in campo restano. Vale anche se batte una Carta Vuoto. Conta come carta ".EXE". Dopo aver vinto lo scontro esce dalla partita a fine turno (dalla 2.9.1), e il Blocco resta. Se non ha una carta di fronte non c'è scontro: niente Blocco, e rimane in campo. Vaelor lo annulla.
- **Don Sbrocco**: Vendetta a tutte le carte del suo lato, lui compreso, ma non alle Carte Vuoto. Non funziona contro chi vince per Supremazia.
- **Chimera**: l'effetto è facoltativo; le adiacenti diventano Vuoto solo se si scambia.
- **Olam'Akhel**: vince la partita (sulla vecchia stampa: il turno).
- **Mr. President**: non colpisce nemmeno gli slot scoperti.

## Carta stampata e dati
Dalla 2.17 coincidono. Le ultime cinque differenze le ha decise l'utente: Guntrox Valore 6, Pinzimonio Esasperato Valore 7, Fabbricante di Maschere costo 3, Gleech .EXE costo 3 e Valore 4, Zerakiel costo 10.
