# Glossario

## Parole del gioco

| Parola | Significato |
|---|---|
| **Slot** | Uno dei tre posti di ogni giocatore |
| **Segnalino** | L'indicatore al centro. Nel codice `marker` |
| **Passo** | Di quanto si muove il segnalino. Aumenta col passare dei turni |
| **Token** | La moneta per giocare le carte. *Disponibili* (`avail`) o *spesi* (`spent`) |
| **Carta Vuoto** | Scudo gratuito: se perde, il segnalino non si muove |
| **Valore** | La forza nello scontro |
| **Vantaggio** | Blu batte Rosso, Rosso batte Verde, Verde batte Blu, Bianco batte tutti. Il Viola (`PURPLE`) resta fuori: non dà e non subisce vantaggi. Con un Nero (`BLACK`) in campo non ne ha nessuno |
| **Supremazia** | Vince a prescindere dal Valore |
| **Vendetta** | Chi la batte viene sconfitto con lei |
| **Effimera** | Quando lascia il campo esce dalla partita invece di andare negli scarti |
| **Blocco** | Uno slot che nel turno dopo non si può usare |
| **Adiacente** | La carta subito a destra o a sinistra, scoperta e dallo stesso lato |

## Parole del codice

| Parola | Significato |
|---|---|
| **Agente** | Chi prende le decisioni per un giocatore |
| **Osservatore** (`watcher`) | Chi riceve gli eventi del motore |
| **Evento** | La notizia che qualcosa è successo: `clash`, `marker`... |
| **Aggancio** (*hook*) | Un momento in cui il motore chiede se una carta vuole intervenire |
| **Effetto continuo** | Vale finché la carta è in campo, e si ricalcola ogni volta |
| **`await`** | "Aspetta qui finché l'altro ha finito, poi riprendi" |
| **Segnale** (`signal`) | Un avviso a cui altri possono collegarsi |
| **Seme** | Il numero da cui nasce tutta la casualità di una partita |
| **Fotografia** (`snapshot`) | Lo stato del tavolo, visto da un giocatore, in un messaggio |
| **Specchio** (`Mirror`) | La copia del duello nel client |
| **Alias** | Il numero provvisorio con cui server e client indicano una carta |
| **Protocollo** | Il modo in cui server e client si parlano |
| **Shader** | Un piccolo programma che gira sulla scheda grafica e colora i pixel |
| **Tween** | Un'animazione che porta un valore da A a B in un certo tempo |
| **Invariante** | Una cosa che deve essere sempre vera |
