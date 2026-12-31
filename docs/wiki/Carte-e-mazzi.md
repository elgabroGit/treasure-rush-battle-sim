# Carte e mazzi

File: [core/card_db.gd](../../core/card_db.gd), [data/cards.json](../../data/cards.json), [data/decks.json](../../data/decks.json).

## Le carte

135 righe: 37 Blu, 37 Rosse, 37 Verdi, 4 Bianche, 7 Viola, 5 Nere e 8 Carte Vuoto, che cambiano solo nell'illustrazione.

```json
"26_BLUE": {
  "nome": "Mr. President", "colore": "BLUE", "costo": 20, "valore": 0,
  "effetto": "Tutte le carte dell'avversario in campo sono rimosse dalla partita. ...",
  "note": "", "keywords": [], "rarita": "Rara"
}
```

| Campo | Uso nel gioco |
|---|---|
| Codice (`26_BLUE`) | Identifica la carta ovunque: effetti, mazzi, immagini, rete |
| `nome` | Si legge, ma **conta anche nelle regole**: certi effetti cercano "Lupo", "Goblin", ".EXE" nel nome. Le eccezioni stanno in `ALSO` di `core/card.gd`: Lupa Effimera conta come "Lupo" |
| `costo`, `valore`, `colore` | Regole |
| `effetto` | Solo testo |
| `keywords` | "Vendetta" ed "Effimera" sono lette dal motore; le altre descrivono |
| `rarita` | Intensità del riflesso sulla carta |
| `note` | Appunti |

Le immagini sono in `assets/cards/<codice>.webp`, con una copia a metà misura in `assets/cards_small/` per gli elenchi lunghi.

> Cambiare un nome può cambiare il funzionamento di altre carte. Cerca sempre `has_name` in `effects.gd`.

## I mazzi

Un mazzo è un elenco di codici. Quelli **di base** stanno in `decks.json` e non si modificano. Quelli **del giocatore** stanno in `user://mazzi.json`.

| Funzione | Compito |
|---|---|
| `cards()` | Tutte le carte. Il file si legge una volta sola |
| `builtin_decks()`, `user_decks()`, `all_decks()` | Mazzi di base, tuoi, tutti |
| `save_user_decks(d)` | Salva |
| `has_colour(colour)` | C'è almeno una carta di quel colore? Decide se mostrare la linguetta Viola |
| `max_copies(id)`, `over_limit(deck)` | 3 copie per carta, 1 per Bianche e Nere |
| `clean_deck_name`, `free_name` | Nomi ripuliti e mai doppi |

Due attenzioni che valgono per qualsiasi salvataggio:

- **Si scrive in un file provvisorio e poi lo si rinomina.** Se il gioco si chiude a metà, il vecchio file è intero.
- **Un file illeggibile non si cancella**: diventa `mazzi.json.rovinato`, così il salvataggio dopo non lo distrugge.

## Il codice da condividere

```
TR1.4C757069.01B302B1.9F3A1C
 │     │        │       └ controllo: primi 6 caratteri dell'impronta MD5
 │     │        └ carte: 01B3 = tre copie della Blu numero 1
 │     └ nome del mazzo, in esadecimale
 └ versione del formato
```

(Il controllo di questo esempio è inventato.)

- Solo lettere, cifre e punti: le chat non lo rovinano.
- `code_to_deck` accetta un messaggio intero e trova da solo il codice, anche se è andato a capo.
- Il controllo distingue "codice incompleto" da "non è un codice".
- Il numero di versione permetterà di cambiare formato senza rompere i codici vecchi.
