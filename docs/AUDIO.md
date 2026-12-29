# File audio

Metti i file nelle cartelle qui sotto con questi nomi esatti: il gioco li usa da solo, senza toccare il codice.
Finché un file manca, suona la versione provvisoria in `assets/audio/placeholder/`: non serve cancellarla,
il tuo file ha sempre la precedenza. Se metti solo `clash`, vale anche per i colori che non hai ancora.
I provvisori si rigenerano con `python tools/make_audio.py [nome]`.

Formati: `.ogg` (consigliato), `.wav`, `.mp3`.
Per avere varianti scelte a caso aggiungi `_1` ... `_5`, per esempio `card_place_1.ogg`, `card_place_2.ogg`.

## Musica: `assets/audio/music/`
| Nome | Quando | Carattere | Durata |
|---|---|---|---|
| `MainMenu` | menu | in uso: `MainMenu.mp3` | loop |
| `Deck_selection` | editor dei mazzi | in uso: `Deck_selection.mp3` | loop |
| `Battle_1` ... `Battle_5` | duello | in uso: 3 brani, a rotazione casuale, mai due volte lo stesso di fila | a fine brano ne parte un altro |

I brani nuovi vanno pareggiati di volume nella tabella `GAIN` di `ui/audio.gd` (obiettivo circa -17 LUFS).

## Effetti indispensabili: `assets/audio/sfx/`
| Nome | Quando | Cosa cercare | Durata |
|---|---|---|---|
| `ui_click` | pulsanti | click secco, digitale | 0,1 s |
| `card_draw` | pesca | fruscio di carte | 0,3 s |
| `card_place` | carta sul tavolo | colpo di carta con un po' di basso | 0,3 s |
| `card_flip` | rivelazione | giro di carta con scia magica | 0,6 s |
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
