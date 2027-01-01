# Pattern usati

Un *pattern* è una soluzione ricorrente a un problema ricorrente. Per ognuno: il problema, come è risolto qui, dove guardare e quanto costa.

## 1. Separare regole e grafica

- **Problema:** se le regole vivono dentro i pulsanti e le animazioni, non si possono provare né far girare su un server.
- **Qui:** `core/` è fatto di oggetti semplici (`RefCounted`), senza nodi, immagini o suoni.
- **Costo:** ogni cosa da mostrare deve passare da un evento.

## 2. Strategia: chi decide è intercambiabile

- **Problema:** umano, computer e giocatore online decidono in modi diversissimi.
- **Qui:** il motore conosce solo quattro domande (`choose_voids`, `choose_play`, `choose`, `arrange`). Chi sa rispondere è un *agente*.
- **Dove:** [Agenti e IA](Agenti-e-IA.md).
- **Costo:** una domanda di tipo nuovo va insegnata a tutti gli agenti.

## 3. Osservatore: il motore racconta

- **Problema:** animazioni, registro, server e controlli hanno bisogno di sapere cosa succede, ma il motore non deve conoscerli.
- **Qui:** `emit(tipo, info)` chiama `on_event` di un solo oggetto, il `watcher`. Chi non conosce un evento lo ignora.
- **Differenza dal classico:** il motore **aspetta** che l'osservatore abbia finito. Così le animazioni restano al passo senza code né semafori.

## 4. Coroutine al posto di una macchina a stati

- **Problema:** una partita si ferma di continuo ad aspettare qualcuno. Di solito servono stati come "aspetto la pesca", "aspetto la scelta"...
- **Qui:** con `await` la funzione si sospende e riprende da dove era. `play_turn()` si legge come il regolamento.
- **Costo:** dopo ogni attesa il mondo può essere cambiato. Per questo dopo ogni `await` il motore controlla `over()`.

## 5. Agganci (hook) per gli effetti

- **Problema:** 129 carte che infrangono le regole, ognuna a modo suo.
- **Qui:** il motore ha punti fissi in cui chiede a `effects.gd` se una carta vuole intervenire.
- **Dove:** [Gli effetti](Effetti.md).

## 6. Calcolare invece di salvare

- **Problema:** i bonus vanno tolti quando la carta che li dava se ne va, si sposta, viene copiata o annullata. Dimenticare un caso è facilissimo.
- **Qui:** Valore, costo e colore non sono mai scritti da nessuna parte. Si ricalcolano dal tavolo a ogni richiesta.
- **Costo:** più calcoli. Con sei carte in campo è irrilevante.

## 7. Provare e annullare

- **Problema:** far capire all'IA quanto vale una mossa, con effetti che si influenzano a vicenda.
- **Qui:** si fa la mossa sul tavolo vero, si guarda il risultato, si rimette tutto com'era. Funziona perché i calcoli continui (punto 6) non lasciano tracce.
- **Attenzione:** tra il provare e l'annullare non deve esserci nessun `await`: altrimenti qualcuno vedrebbe il tavolo a metà.

## 8. Regole come dati

- **Problema:** Duello Libero, stanze online e Modalità esperto vogliono regole diverse.
- **Qui:** `DEFAULT_RULES` è un dizionario e chi crea il duello passa solo le differenze.

## 9. Server autorevole

- **Problema:** chi gioca può modificare il proprio programma.
- **Qui:** la partita gira solo sul server. Il client manda intenzioni e riceve ciò che può vedere.
- **Dove:** [Online](Online.md).

## 10. Fotografia e specchio

- **Problema:** tenere allineati due programmi mandando solo le differenze è fragile: un messaggio perso rovina tutto.
- **Qui:** ogni messaggio porta la **fotografia completa** del tavolo (`View.snapshot`). Il client la applica al suo `Duel` fermo (`Mirror.apply`).
- **Costo:** messaggi più grandi. Un tavolo di carte resta comunque molto piccolo.

## 11. Una sola funzione che ridisegna

- **Problema:** aggiornare a mano ogni pezzo dello schermo lascia prima o poi qualcosa indietro.
- **Qui:** `_refresh()` guarda lo stato e sistema tutto. Si può chiamare in qualsiasi momento, anche due volte di fila.

## 12. Invarianti e partite casuali

- **Problema:** è impossibile scrivere un test per ogni combinazione di 129 carte.
- **Qui:** si definisce ciò che deve essere **sempre** vero e si giocano centinaia di partite a caso.
- **Dove:** [Controlli automatici](Controlli.md).

## 13. Caso ripetibile

- **Problema:** "è successo un errore, ma non so rifarlo".
- **Qui:** ogni duello ha un generatore con un seme. Stesso seme, stessi mazzi, stesse scelte: stessa partita.

## 14. Biglietto usa e getta

- **Problema:** il server di gioco deve sapere chi sei, senza ricevere la chiave del tuo account.
- **Qui:** il gioco chiede un biglietto valido 60 secondi e una volta sola, e lo consegna al server.
- **Dove:** [Account](Account.md).

## Cosa abbiamo scelto di non fare

| Alternativa | Perché no, qui |
|---|---|
| Un file per ogni carta | Con circa cento carte un file unico si legge e si cerca meglio. Con molte di più converrebbe |
| Effetti scritti nei dati, con un piccolo linguaggio | Molte carte sono casi unici: il linguaggio diventerebbe complicato quanto il codice |
| Scene disegnate nell'editor | Le schermate da codice si confrontano e si modificano come testo |
| Calcolare la partita anche nel client | Più veloce, ma il client dovrebbe conoscere le carte coperte |
| Pila di risposte, come in *Magic* | Il gioco non prevede reazioni durante il turno dell'altro |
