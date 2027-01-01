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
| `dark_...` | Storia Segreta |
| `ranked_...` | Scalata: pagine e ricerca, Card Ban Phase, un duello per rank, quasi vittoria e quasi sconfitta, nuova divisione |

Un duello può avere una musica normale diversa da `battle` (`theme_song` in `duel_screen.gd`). La Scalata usa `ranked_winning` e `ranked_losing`.

### Quale canzone

`Playlist.next` sceglie a caso, ma evita il **tema** appena sentito: dopo "Battaglia 1" non arriva la sua variante. Se è rimasto acceso un solo tema, evita almeno la stessa canzone.

### Quando cresce la tensione

`Playlist.group_for` si calcola a inizio turno. Per ogni modalità (`MODES`) il giocatore sceglie in Opzioni, pagina delle canzoni, quando partono "stai per vincere" e "stai per perdere":

| Scelta | Parte | Smette | Di base |
|---|---|---|---|
| Mai | | | Storia, quando vinci |
| All'ultimo passo | A un passo dalla fine | Quando il segnalino torna al centro | Scalata; Storia, quando perdi |
| Presto | Con la regola qui sotto | Quando scatta l'altra | Duello Libero e stanze online |

Con "Presto" conta il tracciato intero, lungo due volte `goal`, da una vittoria all'altra. La musica cambia quando al traguardo manca meno del 35% del tracciato (`TENSION`), oppure un solo passo:

| Passi per vincere | Scatta con un vantaggio di |
|---|---|
| 2 o 3 | 1 passo |
| 4 o 5 | 2 passi |

`now` è il momento che si sta sentendo. Se le canzoni di un momento sono tutte spente, suona la battaglia.

### Le carte Nere

I valori di partenza li può cambiare l'amministratore (`usual`, linguetta "Musica" del [pannello](Amministratore.md)), che con la Master Rule (`master`) li impone a tutti.

Dove è permesso (`slow` in `core/moods.gd`, di base fuori dalla Scalata), con una Nera in campo lo sfondo si scurisce e la musica rallenta (`Audio.tempo`, `SLOW` in `duel_screen.gd`): scende anche il tono, come un disco che rallenta. Torna normale quando la Nera se ne va, quando uno dei due sta per vincere e a fine duello. Le anteprime non rallentano. Nel browser lo fa `playbackRate`, con `preservesPitch` spento.

### Dissolvenze

Due lettori: mentre uno sfuma, l'altro entra. Ogni canzone ha una correzione di volume, misurata una volta, che le porta tutte alla stessa intensità.

### Motivi brevi

`Audio.jingle("ranked_up")` suona una volta sola sopra la musica del momento, che poi riprende. Serve alla promozione nella Scalata.

### Anteprime

Dalle Opzioni si può ascoltare una canzone. `preview` ricorda quella interrotta e il punto in cui era, poi la riprende.

## Nel browser

`WebDeck` ha gli stessi metodi di un lettore di Godot, ma dietro usa l'audio del browser. `audio.gd` quasi non se ne accorge. Vedi [Versione browser](Browser.md).

## I suoni sintetizzati

[tools/make_audio.py](../../tools/make_audio.py) li crea da zero con onde e rumore filtrato. `python tools/make_audio.py nome` ne rifà uno solo.
