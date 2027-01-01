# Menu e schermate

## Navigazione

[ui/main.gd](../../ui/main.gd) è la radice del gioco e resta sempre viva. Contiene ciò che deve sopravvivere ai cambi di schermata: audio, collegamento online, account, aggiornamenti, scelte del menu. `_swap()` sostituisce la schermata corrente.

```mermaid
flowchart TB
    I["Intro"] --> M["Menu"]
    M --> F["Duello Libero"]
    F --> D["Duello"]
    M --> O["Gioca online"]
    M --> A["Account"]
    F --> X["Modalità esperto"]
    M --> E["Editor mazzi"]
    M --> G["Tutte le carte"]
    M --> ST["Storia"]
    ST --> D
    X --> D
    O -- "serve l'accesso" --> A
    O -- "avversario trovato" --> D
    M -. "sopra" .-> OP["Opzioni"]
    M -. "sopra" .-> RU["Come si gioca"]
    OP --> RU
    D -. "sopra" .-> OP
    OP --> C["Canzoni"]
```

Il tasto Indietro di Android passa da `_notification`, che chiude prima ciò che sta sopra.

## I file

### `intro.gd`: l'avvio

Titolo e suono sul vuoto blu, un'onda che lo fa diventare viola, poi il titolo vola al suo posto. Il menu viene costruito sotto, nascosto: al termine è già pronto. Un clic o un tasto la salta. I test la saltano da soli.

### `online.gd`: gioca online

Quattro pagine: elenco, creazione, attesa nella propria stanza, attesa di una risposta. `_go()` è il punto da cui passano tutte le richieste: controlla il mazzo, chiede il biglietto all'account, poi si collega. Le righe dell'elenco non si ricreano a ogni aggiornamento, altrimenti un clic a metà andrebbe perso.

### `account.gd`: il tuo account

Accesso, registrazione, recupero, profilo, partite, sicurezza e dati. Non contiene regole: manda richieste e mostra ciò che il server risponde, errori compresi.

### `deck_editor.gd`: i mazzi

Al centro le carte del mazzo, a sinistra la carta scelta. Il resto è a scomparsa:

| Pulsante | Cosa apre |
|---|---|
| "Mazzi" | Tendina da sinistra che spinge il resto: elenco dei mazzi, nuovo, importa, torna al menu |
| "Aggiungi carte" | Elenco completo da destra, con ricerca e filtri. Sul telefono copre il mazzo |
| "Altro" | Statistiche, duplica, copia codice, elimina |

- `_layout()` è l'unico punto che decide le posizioni, a partire da `menu_t` e `add_t` (quanto sono aperti i due pannelli, da 0 a 1). Le animazioni cambiano solo quei due numeri, e `fit()` lo richiama quando lo schermo cambia misura.
- Nell'elenco il primo clic sceglie la carta (`_pick`), il secondo entro `TWICE_MS` la aggiunge (`_click`).
- `Inspector.zoom` fa volare la carta dal suo posto al centro dello schermo, e al ritorno la rimette dov'è quella di partenza.

- I mazzi di base non si toccano: alla prima modifica diventano una copia tua (`_touch`).
- `_can_leave()` avvisa se ci sono modifiche da salvare.
- Le immagini si caricano un po' per volta e a metà misura, per non bloccare lo schermo.
- `deck_stats.gd` disegna medie, colori e distribuzione dei costi.

### `gallery.gd`: tutte le carte

La bacheca estende `deck_editor.gd`, come fa `story_deck.gd`: ne riusa elenco, ricerca e carta in grande, e nasconde tutto ciò che riguarda il mazzo. Ha in più la linguetta "Vuoto".

### `options.gd` e `settings.gd`: le opzioni

`options.gd` è la finestra, `settings.gd` i valori. Tutto si applica e si salva subito, senza un tasto "Conferma". In `settings.gd` sta anche la velocità dei duelli, che si cambia durante la partita e resta per le prossime. La stessa finestra si apre dal menu e a duello in corso.

### `credits.gd`: i crediti

Dalle Opzioni e dai collegamenti in basso a destra nel menu (`_build_links` di `ui/main.gd`), accanto a termini e dati: chi ha fatto cosa, compreso ciò che è stato creato con l'IA. Gli stessi contenuti sono in `web/crediti.html`, nel README e in `LICENZA-MATERIALI.md`: vanno aggiornati insieme.

### `rules.gd`: come si gioca

Le regole in breve e una carta spiegata. I testi sono nell'elenco `TEXT`, in cima al file. Si apre dal menu e dalle Opzioni, quindi anche durante un duello.

### `tutorial.gd`: la partita guidata

Una partita vera, sul tavolo vero, in cui tutto è preparato: i mazzi escono sempre nello stesso ordine e l'avversario ha le mosse già scritte (`FOE_PLAYS`). Il motore non sa che è un tutorial, perché il file si mette in mezzo con i ruoli che già esistono:

| Ruolo | Che cosa fa qui |
|---|---|
| Agente dell'avversario | Gioca le mosse scritte; dal turno 6 passa la mano all'IA facile |
| Agente del giocatore | Mostra il fumetto, poi gira la domanda a `duel_screen.gd` e accetta solo la mossa della lezione |
| Watcher | Lascia che lo schermo mostri l'evento, poi lo commenta |

`_tell()` è un fumetto da leggere, `_play()`, `_options()` e `_finish_turn()` aspettano una mossa. Il nodo copre tutto lo schermo e `_has_point()` lascia passare i clic solo dove servono: così non si può sbagliare, ma menu e opzioni restano usabili. Il fumetto si sistema da solo accanto alla cosa indicata, in 2D, in 3D e sul telefono.

Ogni turno insegna una cosa: scontro, Carte Vuoto e slot scoperti, colori, Token a zero, effetti e scarti. I conti sono fatti sulle carte usate: se una cambia costo o Valore, la lezione va rivista.

### `story.gd`: la Storia

Bustine, scelta delle carte, scala delle sfide e finale. Ha una pagina sua: [Modalità Storia](Storia.md).

### `ladder*.gd`: la Scalata

Classificata, con pagina propria: [Scalata](Scalata.md).

### `free_duel.gd`: il Duello Libero

Mazzi, avversario e regole di una partita contro il computer. In alto le **modalità veloci**: un tocco cambia tutte le regole insieme.

- `READY` contiene quelle pronte, Classica ed Epica. Per aggiungerne una basta una riga.
- Quelle del giocatore (al massimo 6) si salvano con un nome. Sono una copia delle regole: cambiare i numeri dopo non le tocca.
- È evidenziata la modalità uguale alle regole di adesso, comunque ci si sia arrivati.
- Regole e modalità si salvano nel profilo (`user://online.cfg`, sezione `libero`) e si rileggono con `clean()` e `clean_modes()`.

Le stanze online hanno regole a parte (`opts` in `main.gd`), perché il server accetta solo i valori di `net/protocol.gd`.

### `expert.gd`: la Modalità esperto

`NUMBERS` è una tabella con nome, testo, minimo e massimo: le righe della schermata nascono da lì. I valori salvati passano da `clean()`, perché il file potrebbe essere vecchio o modificato a mano. Vale solo contro il computer: online il server accetta solo i valori di `net/protocol.gd`.

### `debug_panel.gd` e `card_picker.gd`: il debug

Sbirciare, cambiare Token e segnalino, aggiungere carte. Le modifiche sono permesse solo mentre stai posizionando: in quel momento il motore è fermo ad aspettarti. Dopo ogni modifica i totali attesi vengono ricalcolati, altrimenti i [controlli](Controlli.md) darebbero un falso allarme.

### `discard_view.gd`: gli scarti

Un clic sugli scarti, tuoi o avversari, elenca le carte dalla più recente; un clic su una carta la mostra in grande. I mazzi non si aprono, perché il loro contenuto è segreto. Gli scarti invece sono pubblici e il server li manda già a entrambi.

I mazzetti sul tavolo si ridisegnano a ogni mossa. Per non perdere un clic a metà, a riceverlo sono due aree fisse (`_make_heap()` in `duel_screen.gd`). Se gli scarti cambiano con la finestra aperta, l'elenco si aggiorna.

## I mattoni comuni

| File | Compito |
|---|---|
| `style.gd` | Colori, caratteri, tema, riquadri, etichette |
| `inspector.gd` | Carta a tutto schermo e domande sì/no |
| `stepper.gd` | Un numero con - e +, che corre tenendo premuto |
| `flow.gd` | Verso degli scontri: frecce tra gli slot e scia numerata dopo i posizionamenti. `_way()` di `duel_screen.gd` lo calcola dal turno, specchiato per chi online è il giocatore 1 |
| `token_bar.gd` | I Token come gemme; oltre 10 diventa "18 × gemma" |

### PC e telefono

C'è una sola interfaccia. `Style.touch()` dice se si usa il dito, `Style.px(mouse, dito)` sceglie la misura. Dal PC si prova con `-- --touch`.

**Schermi larghi.** Il gioco è disegnato su 1920x1080. Sui telefoni lo schermo è più largo: `_fit()` di `main.gd` tiene il gioco al centro e mette lo spazio in più in `Style.margin`.

| Funzione di `style.gd` | A cosa serve |
|---|---|
| `full()` | Il rettangolo di tutto lo schermo, margini compresi |
| `left(x)`, `right(x)` | Distanza dal bordo vero, evitando la fotocamera |
| `bleed(nodo)` | Il nodo riempie sempre tutto lo schermo (sfondi, lampi) |
| `cover(finestra)` | Oscura tutto ciò che sta dietro a una finestra |

**Menu del telefono.** `_touch_menu` mostra poche voci, grandi. Le regole del duello stanno in una finestra a parte.

**Lettura.** Tenendo premuta una carta, `Inspector.open` la mostra a tutto schermo; un tocco torna indietro. Il testo è il più grande possibile che ci sta.
