# Modalità Storia

File: [core/story.gd](../../core/story.gd) (regole e salvataggio), [data/story.json](../../data/story.json) (testi e mazzi), [ui/story.gd](../../ui/story.gd) (schermate), [ui/story_deck.gd](../../ui/story_deck.gd) (editor del mazzo). Si gioca solo contro il computer, con o senza account.

## Come funziona

```mermaid
flowchart LR
    I["Presentazione"] --> B["5 bustine"]
    B --> S["Scegli 10 carte<br/>15 + 10 = 25"]
    S --> L["Scala: sfida n"]
    L --> D["Duello"]
    D -- "sconfitta: bustine nuove" --> B
    D -- "vittoria" --> P["Bustina premio"]
    P --> L
    D -- "vinta la 21" --> F["Finale"]
```

La fase attuale sta in `phase`: `intro`, `packs`, `draft`, `ladder`, `reward`, `over`, `end`. `show_phase()` di `ui/story.gd` mostra la schermata giusta. Ogni caccia nuova riparte dalla presentazione (`restart()`), che dalla seconda volta si può saltare.

- Il mazzo è sempre di **25 carte esatte**, scelte tra quelle possedute. `problem()` dice perché un mazzo non va bene. Si prepara nello stesso editor della modalità libera: `story_deck.gd` estende `deck_editor.gd` e cambia solo le regole, cioè `limit()` (copie possedute), `room()` (25 carte) e il salvataggio.
- **Chi perde ricomincia da capo**: carte e sfide vinte si perdono, le bustine sono nuove. Resta il record (`best`) e il numero di cacce (`tries`). Una patta si rigioca.
- Le carte scartate nella prima scelta restano nella collezione.

## Le campagne

"Storia" nel menu apre la scelta della campagna (`show_campaigns()` in `ui/story.gd`):

| Campagna | Nome nel codice | Quando si gioca |
|---|---|---|
| Scalata del Forte | `forte` | Sempre |
| Discesa sotto il Forte | `segreta` | Dopo aver vinto la [Storia Segreta](#la-storia-segreta) una volta. Prima è un riquadro "???" |

Ogni campagna ha la sua partita: carte, mazzo, sfide vinte e duello in pausa. In `core/story.gd` quella che si sta giocando sta nelle variabili di sempre, le altre aspettano in `parked`. `select()` le scambia, `peek()` guarda a che punto è una campagna senza aprirla. I record e il numero di cacce valgono per tutte le partite di quella campagna.

Dopo un duello si torna dov'eri, senza ripassare dalla scelta (`direct`).

**Aggiungerne una:** nome in `CAMPAIGNS`, condizione in `can_play()`, riquadro in `_campaign()`. Se ha una struttura diversa servono anche le sue fasi in `show_phase()` e i suoi controlli in `_valid_run()`.

## Le bustine

Questi sono i valori originali: il [pannello amministratore](Amministratore.md) può cambiarli per ogni fase.

Cinque carte diverse: tre Comuni, una Non Comune e una a sorpresa.

| Carta a sorpresa | Probabilità |
|---|---|
| Non Comune | 73% |
| Rara | 25% |
| Segreta (Bianche e Nere) | 2%, solo dopo 11 vittorie |

- Le carte dell'ultima bustina hanno il bordo dorato e la linguetta "NEW" nell'editor (`fresh` nel salvataggio), fino alla vittoria dopo. L'editor si apre sulla linguetta "NEW": le carte trovate dalle ultime alle prime (`found`).
- **Bianche e Nere escono solo per le ultime 10 sfide** (`SECRET_FROM`). Prima, al loro posto, arriva una Non Comune.
- A parità di rarità ogni carta ha la stessa probabilità, con due eccezioni: le "Comune (2)" valgono doppio, perché esistono in doppia copia, e le 13 carte più forti nelle simulazioni (`STRONG_CARDS`) escono il 40% in meno.
- Non escono carte di cui si hanno già tutte le copie giocabili.
- Le Carte Vuoto non si trovano. Rodolfo sì, dalla 2.15: prima era escluso (`BANNED`).
- **Il contenuto si decide e si salva prima di aprire la bustina.** Chiudere il gioco non serve a cambiarlo.

### Effetti

L'apertura è `ui/unpack.gd`, la stessa della [Scalata](Scalata.md): la bustina trema e si carica (`pack_charge`), scoppia (`pack_open`, o `pack_open_rare` se dentro c'è almeno una Rara), poi le carte si scoprono una per volta. Il colore della luce anticipa la carta migliore. `_reveal()` cambia lo spettacolo secondo la rarità: un lampo per le Comuni, scintille azzurre per le Non Comuni, buio e colonna d'oro per le Rare, buco nero e supernova per le Segrete. Il colore della luce che esce dalla bustina anticipa la carta più rara. `aura.gdshader` è la luce che resta dietro la carta.

**Tenendo premuto** lo schermo (o il mouse) mentre una bustina si apre, tutto va al doppio: `_process()` mette `Engine.time_scale` a 2, che accelera insieme attese, carte ed effetti, e lo riporta a 1 quando si lascia. Le carte si possono ingrandire alla fine dell'apertura.

**"Salta le bustine"**, solo per le cinque iniziali, le apre tutte insieme (`_skip_packs()`) e porta alla scelta delle 10 carte. Il contenuto è lo stesso, perché era già deciso.

## La scala

`rules(n)` prepara le regole del duello. Crescono tutte insieme:

| Sfida | Token a testa | Passi per vincere | Il passo cresce ogni |
|---|---|---|---|
| 1-3 | 10-12 | 3 | 10 turni |
| 4-6 | 13-15 | 4 | 8 turni |
| 7-9 | 16-18 | 5 | 6 turni |
| 10-12 | 19-21 | 6 | 5 turni |
| 13-15 | 22-24 | 7 | 4 turni |
| 16-18 | 25-27 | 8 | 3 turni |
| 19-20 | 28-29 | 9 | 2 turni |
| 21 | 30 | 10 | turno |

I primi 15 avversari usano i mazzi di base, con qualche carta cambiata. Gli ultimi 6 sono i boss, e solo gli ultimi tre hanno una o due Bianche.

`slips` dice quanto spesso l'avversario si distrae e gioca una mossa a caso: dal 55% della prima sfida al 15% dei boss. `brain`, se c'è, è il livello dell'IA (0 Facile, 1 Normale, 2 Spietata, 3 Cheater): di base tutte le sfide usano la Normale.

Chi perde trova il codice del proprio mazzo, da copiare o da salvare tra i mazzi per i duelli liberi (`_keep_deck` in `ui/story.gd`).

I mazzi sono stati tarati con un simulatore: un giocatore finto apre le bustine, compone il mazzo e affronta il computer. Un giocatore bravo vince circa il 95% dei duelli all'inizio, l'85% verso la quindicesima sfida, l'80% contro i primi boss e il 60% contro l'ultimo. Tutti di fila gli riescono circa una volta su 40. Cambiare le probabilità delle bustine sposta molto questi numeri: poi gli avversari vanno ritarati.

## La Storia Segreta

Chi vince la Storia trova, nella caccia dopo, una carta tutta nera alla fine delle cinque bustine iniziali. Può lasciarla dov'è e giocare la Storia normale, oppure toccarla: `enter_dark()` accende `dark` e da lì la scala è un'altra, con **10 ombre** e mazzi pieni di Nere. Si sceglie il mazzo dalle stesse bustine. 

**Vale una volta sola** (`dark_key`): si guadagna vincendo la Storia e si consuma lasciando la carta (`skip_dark()`) o entrando. Dopo una sconfitta bisogna vincere di nuovo la Storia normale.

**Dopo averla vinta** (`dark_won()`) la carta nera non compare più: la Segreta diventa la campagna "Discesa sotto il Forte", da rigiocare quando si vuole. Comincia con le sue cinque bustine, uguali a quelle iniziali della Scalata, e chi perde ricomincia da lì. La prima discesa, quella della carta nera, resta invece dentro la Scalata: finché non è vinta, il "???" non svela niente.

**Un solo elenco.** Le ombre stanno in `data/story.json` sotto `dark`, ma `data()` le accoda alle 21 sfide. `here()` dà la posizione nell'elenco (sfide vinte, più 21 se `dark`) e vale anche come fase delle bustine. Così regole, pannello amministratore, prove e duelli in pausa non hanno bisogno di casi a parte.

| Ombra | Token a testa | Passi per vincere | Il passo cresce ogni |
|---|---|---|---|
| 1-2 | 14, 16 | 4 | 8 turni |
| 3-4 | 18, 20 | 5 | 7, 6 turni |
| 5-6 | 22, 24 | 6 | 5 turni |
| 7 | 26 | 7 | 4 turni |
| 8 | 28 | 8 | 3 turni |
| 9 | 30 | 9 | 2 turni |
| 10 | 34 | 10 | turno |

Le pari sono i boss: Snatcher, Vakoou, Compagna di morte, Mietitore e Zjerdonich.

**Bustine:** una Comune, una Non Comune e tre a sorpresa (50% Non Comune, 40% Rara, 10% Segreta). Le Segrete sono solo Nere, le Viola escono il doppio. Il dono all'ingresso e il premio della quinta ombra hanno una Nera sicura (`sure_secret`). In una discesa completa si trovano in media 4 delle 5 Nere.

**Difficoltà:** stesso simulatore descritto sopra, con un giocatore finto che compone il mazzo da solo. Vince circa il 98% dei duelli alla prima ombra, l'80% a metà e il 55% contro Zjerdonich. Tutte di fila gli riescono circa una volta su 14.

**Atmosfera:** il parametro `dark` di `nebula.gdshader` spegne lo sfondo e aggiunge vene viola; le canzoni sono sue (`dark_...` in `ui/playlist.gd`, dalla 2.16). Nella pagina delle canzoni compaiono solo a chi ci è già entrato, per non svelarla.

**Salvataggio:** la fase si scrive con `segreta:` davanti. Una versione del gioco che non conosce la Storia Segreta la rifiuta e chiede di aggiornare, invece di leggerla come una sfida normale. Con più campagne in corso davanti c'è anche `campagne:` (`MORE`): una versione prima della 2.23 cancellerebbe le altre.

## Pausa a metà duello

In un duello della Storia "Abbandona" diventa "Pausa". Il duello si salva a ogni risposta, quindi si riprende anche se il gioco è stato chiuso di colpo.

Non si salva la situazione del tavolo: si salvano il **numero della partita** e le **risposte del giocatore**. Tutto il caso del motore, IA compresa, viene dallo stesso generatore: ripetendo le risposte la partita torna identica. Se ne occupa `core/replay_agent.gd`, un agente che sta davanti a quello vero:

1. ripete le risposte salvate, senza grafica;
2. all'ultima collega lo schermo, così si rivede cosa ha provocato;
3. poi passa le domande al giocatore e annota ogni risposta nuova.

Riaprire il gioco quindi non cambia le carte pescate e non evita una sconfitta. Se nel frattempo è uscita una versione nuova, il duello riparte dall'inizio, perché le regole potrebbero essere cambiate.

## Salvataggio

Dove finisce il salvataggio, sul dispositivo o nell'account, è spiegato [in fondo](#dove-si-salva). Si scrive un file temporaneo e poi lo si rinomina, così un'interruzione non lascia un salvataggio a metà. Un file illeggibile viene messo da parte come `.rovinato` e si ricomincia. La vittoria si salva appena il duello finisce (segnale `ended` di `duel_screen.gd`), prima della schermata "Vittoria".

## Cambiare la storia

Testi, nomi, mazzi, passi (`goal`), crescita (`grow`) e distrazione (`slips`) sono in `data/story.json`: per ritoccarli non serve toccare il codice. `face` è la carta mostrata come ritratto. Gli stessi valori, e le probabilità delle bustine, si provano e si pubblicano anche dal [pannello amministratore](Amministratore.md). Poi lancia `tests/story_test.gd`, che controlla mazzi e regole di tutte le sfide.

## Dove si salva

| Chi gioca | Dove |
|---|---|
| Senza account | `user://storia.json`, su questo dispositivo |
| Con l'account | Nell'account. Sul dispositivo resta una copia, `user://storia_<nome>.json` |

`Story.save()` scrive sempre il file e poi chiama `Story.on_save`. Il nucleo non sa altro: è [net/story_sync.gd](../../net/story_sync.gd) che manda il salvataggio all'account.

Quando si apre la Storia con l'account, `open()` decide quale salvataggio vale:

| Situazione | Cosa succede |
|---|---|
| Aperta su un altro dispositivo | Avviso: se il giocatore conferma, l'altro si interrompe |
| L'account non ha una Storia, il dispositivo sì | Propone di portarla nell'account |
| Si era giocato senza connessione, e nessun altro ha giocato | I progressi vanno nell'account |
| Si era giocato senza connessione, e anche altrove | Sceglie il giocatore quale tenere |
| Il server non risponde | Si può continuare con la copia, se c'è |

La copia ricorda da quale salvataggio dell'account viene (`rev`) e se ha cose non ancora mandate (`dirty`).
