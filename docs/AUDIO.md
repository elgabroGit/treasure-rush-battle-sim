# File audio

Metti gli effetti nella cartella `assets/audio/sfx/` con questi nomi esatti: il gioco li usa da solo, senza toccare il codice.
Finché un file manca, suona la versione provvisoria in `assets/audio/placeholder/`: non serve cancellarla,
il tuo file ha sempre la precedenza. Se metti solo `clash`, vale anche per i colori che non hai ancora.
I provvisori si rigenerano con `python tools/make_audio.py [nome]`.

Formati: `.ogg` (consigliato), `.wav`, `.mp3`.
Per avere varianti scelte a caso aggiungi `_1` ... `_5`, per esempio `card_place_1.ogg`, `card_place_2.ogg`.

## Musica: `assets/audio/songs/`
Le canzoni sono elencate in `ui/playlist.gd`: momento, nome mostrato nelle Opzioni, tema e correzione di volume.
Per aggiungerne una: metti l'mp3 nella cartella e aggiungi la sua riga nell'elenco.

| Momento | File | Quando |
|---|---|---|
| `battle` | `Battle_1`, `_2`, `_3` e le loro `_var` | duello, a caso; mai due versioni dello stesso tema di fila |
| `winning` / `losing` | `Winning_1-2` / `Losing_1-2` | manca meno del 35% dei passi del tracciato, o uno solo (si decide a inizio turno). Resta finché non scatta l'altra |
| `menu` / `deck` | `MainMenu_1-2` / `DeckBuild_1-2` | menu / editor dei mazzi, alternate |
| `story_...` | `Story_...` | Storia: presentazione, scala, bustine, sfide, boss, finale |
| `dark_...` | `Dark_...`, due versioni ciascuna | Storia Segreta: `intro`, `map`, `packs`, `battle` (sfide), `boss` (ombre), `final` (Zjerdonich), `ending` |
| `ranked_...` | `Ranked_...`, due versioni ciascuna (Maestro ha due temi, A e B) | Scalata: `lobby` (pagine e ricerca), `ban`, `bronzo`-`maestro` (duello, secondo il proprio rank), `winning`, `losing`, `up` (3 secondi, solo cambiando divisione) |
| `victory` / `gameover` | `Victory_1-2` / `GameOver_1-2` | fine partita, una volta sola |

I file `Dark_` e `Ranked_` sono già stati alzati a -17 LUFS e hanno correzione 0: gli originali erano troppo bassi, e nel browser il volume si può solo abbassare.
La correzione porta tutte a circa -17 LUFS: si misura con `ffmpeg -i file.mp3 -af ebur128 -f null -`.
Se la musica e' spenta, a fine partita suonano gli effetti `victory` e `defeat`.

## Effetti indispensabili: `assets/audio/sfx/`
| Nome | Quando | Cosa cercare | Durata |
|---|---|---|---|
| `intro_swoosh` | titolo all'avvio | swoosh ampio con coda cosmica | 2-3 s |
| `ui_click` | pulsanti | click secco, digitale | 0,1 s |
| `card_draw` | pesca | fruscio di carte | 0,3 s |
| `card_place` | carta sul tavolo | colpo di carta con un po' di basso | 0,3 s |
| `card_flip` | rivelazione | giro di carta con scia magica | 0,6 s |
| `pack_charge` | la bustina trema e si carica | energia che sale, scricchiolii sempre più fitti | 1 s |
| `pack_open` / `pack_open_rare` | la bustina scoppia; la seconda se dentro c'è almeno una Rara | strappo, colpo e accordo luminoso | 1-3 s |
| `crumble_uncommon` / `_rare` / `_secret` | una carta si sbriciola (le Comuni usano `card_draw`) | vetro che si rompe, sempre più grande | 1-2 s |
| `shards_uncommon` / `_rare` / `_secret` | i Frammenti arrivano nel contatore (le Comuni usano `marker_good`) | note che salgono, sempre più ricche | 1-4 s |
| `portal_open` / `portal_close` | il portale dell'Officina si apre e si chiude, sbriciolando e creando | soffio che sale, soffio che scende | 1-2 s |
| `forge_common` / `_uncommon` / `_rare` / `_secret` | una carta creata nell'Officina prende forma | colpi di martello sull'incudine, poi un accordo sempre più ricco | 1-4 s |
| `flow` | posizionamenti finiti, scia nel verso degli scontri | fruscio con tre note che salgono | 0,8 s |
| `card_burn` | carta eliminata | fiammata, disintegrazione | 0,8 s |
| `turn_start` | inizio turno | gong o whoosh profondo | 1 s |
| `clash` | scontro | impatto pesante, metallo ed energia | 0,7 s |
| `void_shield` | una Vuoto para | scudo di energia, vetro | 0,7 s |
| `effect` | si attiva un effetto | bagliore magico | 0,7 s |
| `marker_good` | segnalino verso di te | nota ascendente | 0,5 s |
| `marker_bad` | segnalino verso l'avversario | nota discendente, cupa | 0,5 s |
| `attack_medium` | slot vuoto colpito, Valore 11-20 | raggio potente | 1 s |
| `attack_charge` | carica prima del colpo grande | energia che sale | 0,9 s |
| `attack_big` | slot vuoto colpito, Valore 21-98 | esplosione enorme | 2-3 s |
| `attack_cosmic_charge` | carica del 99 | risucchio, buco nero | 2,7 s |
| `attack_cosmic` | esplosione del 99 | supernova | 4-7 s |
| `victory` | vittoria | fanfara epica | 3-6 s |
| `defeat` | sconfitta o patta | accordo cupo che si spegne | 3-5 s |

## Effetti facoltativi: `assets/audio/sfx/`
| Nome | Quando | Cosa cercare | Ripiego |
|---|---|---|---|
| `clash_blue` | vince una Blu | acqua, ghiaccio | `clash` |
| `clash_red` | vince una Rossa | fuoco, esplosione | `clash` |
| `clash_green` | vince una Verde | legno, terra, radici | `clash` |
| `clash_white` | vince una Bianca | luce, coro | `clash` |
| `clash_draw` | pareggio | doppio colpo sordo | `clash` |
| `open_hit` | slot vuoto colpito, Valore fino a 10 | raggio, laser | `clash` |
| `vendetta` | Vendetta | lama, urlo distorto | `clash` |
| `supremacy` | Supremazia, aumento del passo | accordo divino | `effect` |
| `summon` | evocazione da un effetto | portale che si apre | silenzio |
| `advantage` | vantaggio di colore | accento brillante | silenzio |
| `token_spend` | paghi Token | cristalli che tintinnano | silenzio |
| `token_recover` | recuperi i Token | cascata di cristalli | silenzio |
| `card_hover` | mouse su una carta | tick leggerissimo | silenzio |
| `card_select` | selezioni una carta | scatto morbido | silenzio |
| `ui_error` | Token insufficienti | buzz breve | silenzio |

Consigli: togli il silenzio iniziale, tieni gli effetti a un volume simile tra loro e controlla la licenza.
