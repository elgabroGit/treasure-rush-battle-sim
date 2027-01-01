# Shader

Uno shader è un piccolo programma che gira sulla scheda grafica e decide il colore di ogni pixel. Tutti stanno in `shaders/` e si caricano con `Style.shader("nome")`.

| File | Cosa disegna | Usato da |
|---|---|---|
| `letters` | Scritte di metallo colorato con un riflesso; `rainbow` per le carte Segrete | Scalata |
| `nebula` | Sfondo: nebulosa e stelle. `rank` lo colora nella Scalata, `rainbow` a Maestro; `evil` lo fa nero con vene rosse se c'è una Nera in campo. `mood` lo porta verso nero e rosso che pulsa se perdi, oro e luce se vinci | Menu, tavolo, schermate |
| `table` | Griglia esagonale con un impulso che parte dal centro | Tavolo |
| `slot` | Cornice runica; `active` se puoi giocarci, `blocked` se è bloccato | Tavolo |
| `track` | Tracciato del segnalino: due energie che si contendono la sfera | Tavolo |
| `card` | Faccia: angoli tondi, riflesso, lampo, grigio, dissoluzione a fuoco | Carta |
| `card_back` | Dorso con la gemma | Carta |
| `beam` | Raggio d'attacco | Effetti |
| `portal` | Il portale dell'Officina: ci entrano i Frammenti quando si sbriciola, ne escono quando si crea (`way`) | Effetti |
| `impact` | Stella nel punto dello scontro | Effetti |
| `shield` | Cupola delle Carte Vuoto | Effetti |
| `shockwave` | Onda che deforma lo schermo | Effetti |
| `cosmic` | Buco nero e supernova, per attacchi da 99 in su | Effetti |
| `rays` | Raggi del finale | Tavolo |
| `title` | Titolo in metallo dorato | Menu |
| `star` | Premi: stella d'oro, o nera che fuma | Bacheca, online, finale |
| `singularity` | Premio finale: il buco nero di `cosmic`, sempre acceso e arcobaleno | Bacheca, online, annuncio del premio |
| `badge` | Medaglie della Scalata: metallo e simbolo | Bacheca, online, annuncio del premio |
| `beckon` | Luce che gira sul bordo di un pulsante, con colore e forza a scelta (`Style.glow`) | Tutorial non ancora fatto, tuo mazzo, "Nuovo mazzo" (oro), "Aggiungi carte" (verde), "Elimina" (rosso), "Torna al menu" (azzurro, più discreto) |
| `rank` | Stemma del rank: colore, ali e corona per la divisione, gemme per il gradino | Scalata, profilo, duello |
| `portrait` | Illustrazione di una carta ritagliata tonda | Immagine del profilo |
| `intro`, `intro_title` | Vuoto e titolo dell'avvio | Intro |
| `table3d` | Il tavolo in prospettiva | [Vista 3D](Carte-e-3D.md) |

## Le versioni leggere

`nebula_lite`, `table_lite`, `card_lite` e `card_back_lite` hanno **gli stessi parametri** delle versioni piene, ma calcoli molto più semplici.

Quando si spegne un effetto dalle Opzioni, [ui/settings.gd](../../ui/settings.gd) sostituisce il **codice** dello shader dentro la risorsa condivisa. Tutti i nodi che la usano cambiano insieme, anche a partita in corso, e nessuno di loro sa che è successo.

## Tecniche che ritornano

| Tecnica | Dove | In breve |
|---|---|---|
| Rumore a più strati (`fbm`) | `nebula`, `intro` | Macchie sommate a scale diverse: sembrano nuvole |
| Parametro `t` da 0 a 1 | `impact`, `beam`, `cosmic`... | Lo shader descrive tutta la vita dell'effetto, il codice fa solo scorrere il tempo |
| Dissoluzione con soglia | `card` | Un rumore e una soglia che sale: la carta si consuma a macchie, col bordo acceso |
| Lettura dello schermo | `shockwave`, `cosmic` | Si ridisegna ciò che c'è sotto, spostato |

## Due formule da tenere uguali

- `intro` e `nebula`: alla fine dell'avvio lo sfondo deve essere identico, o si vedrebbe un salto.
- `table3d` e `ui/table3d.gd`: stessa prospettiva, nei due versi.
