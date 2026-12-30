# Audio e canzoni

File: [ui/audio.gd](../../ui/audio.gd), [ui/playlist.gd](../../ui/playlist.gd), [ui/songs.gd](../../ui/songs.gd), [ui/web_deck.gd](../../ui/web_deck.gd). Elenco completo dei suoni in [docs/AUDIO.md](../../docs/AUDIO.md).

## Effetti sonori

```gdscript
Audio.play("clash_blue", "clash")   # suono, e ripiego se manca
```

La ricerca segue quest'ordine:

1. il suono, in `assets/audio/sfx/` (file definitivi)
2. il ripiego, nella stessa cartella
3. il suono, in `assets/audio/placeholder/sfx/` (sintetizzati)
4. il ripiego, tra i sintetizzati

Per sostituire un suono basta aggiungere un file con quel nome. Con `_1`, `_2`... si aggiungono varianti scelte a caso; l'altezza cambia leggermente ogni volta, per non stancare.

Ci sono 14 voci: se sono tutte occupate il suono si perde, invece di tagliarne un altro.

## Canzoni

Chi chiama non sceglie una canzone, ma un **momento**: `Audio.music("battle")`. Le canzoni di ogni momento sono in `Playlist.GROUPS`.

| Momento | Quando |
|---|---|
| `menu`, `deck` | Menu e stanze online, editor dei mazzi |
| `battle` | Duello |
| `winning`, `losing` | Manca poco alla fine |
| `victory`, `gameover` | Fine partita, una volta sola |
| `story_...` | Storia: presentazione, scala, bustine, sfide 1-7, sfide 8-15, boss, boss finale, finale |

Un duello può avere una musica normale diversa da `battle` (`theme_song` in `duel_screen.gd`). Nella Storia (`story_group()`) quella musica lascia il posto solo a `losing`, quando manca un passo alla sconfitta, e torna quando il segnalino arriva almeno al centro. Le regole qui sotto valgono per la modalità libera e online.

### Quale canzone

`Playlist.next` sceglie a caso, ma evita il **tema** appena sentito: dopo "Battaglia 1" non arriva la sua variante. Se è rimasto acceso un solo tema, evita almeno la stessa canzone.

### Quando cresce la tensione

`duel_group(marker, goal, now, base)` si calcola a inizio turno. Il tracciato intero è lungo due volte `goal`, da una vittoria all'altra. La musica cambia quando al traguardo manca meno del 35% del tracciato (`TENSION`), oppure un solo passo:

| Passi per vincere | Scatta con un vantaggio di |
|---|---|
| 2 o 3 | 1 passo |
| 4 o 5 | 2 passi |

`now` è il momento che si sta sentendo. Una volta scattata, la musica resta anche se il segnalino torna indietro, finché non scatta quella opposta. Se le canzoni di un momento sono tutte spente, suona la battaglia.

### Dissolvenze

Due lettori: mentre uno sfuma, l'altro entra. Ogni canzone ha una correzione di volume, misurata una volta, che le porta tutte alla stessa intensità.

### Anteprime

Dalle Opzioni si può ascoltare una canzone. `preview` ricorda quella interrotta e il punto in cui era, poi la riprende.

## Nel browser

`WebDeck` ha gli stessi metodi di un lettore di Godot, ma dietro usa l'audio del browser. `audio.gd` quasi non se ne accorge. Vedi [Versione browser](Browser.md).

## I suoni sintetizzati

[tools/make_audio.py](../../tools/make_audio.py) li crea da zero con onde e rumore filtrato. `python tools/make_audio.py nome` ne rifà uno solo.
