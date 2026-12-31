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

## Le bustine

Questi sono i valori originali: il [pannello amministratore](Amministratore.md) può cambiarli per ogni fase.

Cinque carte diverse: tre Comuni, una Non Comune e una a sorpresa.

| Carta a sorpresa | Probabilità |
|---|---|
| Non Comune | 73% |
| Rara | 25% |
| Segreta (Bianche e Nere) | 2%, solo dopo 11 vittorie |

- Le carte dell'ultima bustina hanno il bordo dorato e la linguetta "NEW" nell'editor (`fresh` nel salvataggio), fino alla vittoria dopo. L'editor si apre sulla linguetta "NEW": le carte trovate dalle ultime alle prime (`found`).
- **Bianche e Nere escono solo per le ultime 10 sfide** (`SECRET_FROM`). Le Nere contano come Segrete qualunque sia la rarità scritta nei dati (`Story.rarity`). Prima, al loro posto, arriva una Non Comune.
- A parità di rarità ogni carta ha la stessa probabilità, con due eccezioni: le "Comune (2)" valgono doppio, perché esistono in doppia copia, e le 12 carte più forti nelle simulazioni (`STRONG_CARDS`) escono il 40% in meno.
- Non escono carte di cui si hanno già tutte le copie giocabili.
- Rodolfo e le Carte Vuoto non si trovano.
- **Il contenuto si decide e si salva prima di aprire la bustina.** Chiudere il gioco non serve a cambiarlo.

### Effetti

`_reveal()` di `ui/story.gd` cambia lo spettacolo secondo la rarità: un lampo per le Comuni, scintille azzurre per le Non Comuni, buio e colonna d'oro per le Rare, buco nero e supernova per le Segrete. Il colore della luce che esce dalla bustina anticipa la carta più rara. `aura.gdshader` è la luce che resta dietro la carta.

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

`slips` dice quanto spesso l'avversario si distrae e gioca una mossa a caso: dal 55% della prima sfida al 15% dei boss.

I mazzi sono stati tarati con un simulatore: un giocatore finto apre le bustine, compone il mazzo e affronta il computer. Un giocatore bravo vince circa il 95% dei duelli all'inizio, l'85% verso la quindicesima sfida, l'80% contro i primi boss e il 60% contro l'ultimo. Tutti di fila gli riescono circa una volta su 40. Cambiare le probabilità delle bustine sposta molto questi numeri: poi gli avversari vanno ritarati.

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
