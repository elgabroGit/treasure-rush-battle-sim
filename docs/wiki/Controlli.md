# Controlli automatici

File: [core/checker.gd](../../core/checker.gd). Non cambia mai nulla: guarda e riferisce.

## L'idea

Un test normale dice: "in questa situazione deve succedere questo". Con tante carte le situazioni sono troppe. Un **invariante** dice invece: "qualunque cosa succeda, questo deve essere vero". Poi si gioca a caso e si guarda se regge.

## Durante un duello

`duel_errors(d, want, moment)` controlla:

| Sempre vero | Errore che scopre |
|---|---|
| Il numero totale di carte non cambia | Carte sparite o duplicate da un effetto |
| Una carta non è in due posti | Spostamenti fatti a metà |
| Ogni pila contiene solo carte del suo proprietario | Carte rubate finite negli scarti sbagliati |
| Chi non è in campo è "pulito" | Bonus o stato rimasti attaccati |
| I Token totali non aumentano e non sono negativi | Pagamenti sbagliati |
| Il segnalino resta nei limiti; se è al traguardo c'è un vincitore | Fine partita non riconosciuta |
| Nessun Valore negativo | Calcoli sbagliati |
| A fine turno nessuna carta è ancora sconfitta o trasformata | Pulizia incompleta |

`want` sono i totali presi all'inizio con `totals(d)`. Si controlla solo nei `MOMENTS`, quando il tavolo è in ordine: a metà di una scelta una carta può essere "in mano all'effetto".

## Partite casuali

`random_game(numero, regole)` crea due mazzi a caso, fa giocare due IA e restituisce gli errori. Il numero decide mazzi e caso: **la stessa partita si può rifare**.

`Guard` è un osservatore che, a ogni evento, chiama `duel_errors`. È un buon esempio di quanto sia comodo il pattern: nessuna riga del motore è stata cambiata.

## I dati delle carte

`card_report()` cerca dati mancanti, immagini assenti, nomi doppi, parentesi non chiuse, parole chiave sconosciute, carte senza effetto e mazzi non in regola. Divide i risultati in **errori** e **cose da guardare**.

## Dove si usa

- **Modalità esperto → "Controlla carte e motore"**: dati più 200 partite con le regole scelte
- **Modalità debug**: un controllo a ogni evento della tua partita
- **Test**: vedi [Test](Test.md)
