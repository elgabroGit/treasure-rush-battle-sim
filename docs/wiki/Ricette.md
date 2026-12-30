# Ricette

## Aggiungere una carta

Le carte in preparazione stanno in [expansions/](../../expansions/LEGGIMI.md), con le specifiche di dati, immagini e regole.

1. In `data/cards.json` aggiungi la riga, con un codice nuovo.
2. Metti l'immagine in `assets/cards/<codice>.webp`, poi `python tools/make_small_cards.py`.
3. In `core/effects.gd` scrivi l'effetto nel momento giusto:

```mermaid
flowchart TB
    A{"Si può dedurre<br/>dal tavolo di adesso?"} -- sì --> B{"Cosa cambia?"}
    B -- Valore --> V["value"]
    B -- costo --> C["cost"]
    B -- colore --> K["colour"]
    B -- "chi vince" --> S["supremacy o adjust_result"]
    A -- no --> D{"Quando succede?"}
    D -- "giocandola" --> P["on_pay"]
    D -- "alla rivelazione" --> R["on_reveal + ON_REVEAL<br/>+ MOVERS se sposta carte"]
    D -- "dopo lo scontro" --> F["after_fight"]
```

4. Se fa scegliere, usa `_ask` e dai uno `score` a ogni opzione: l'IA saprà usarla.
5. Aggiungi un test e lancia le partite casuali.
6. Scrivi le interpretazioni dubbie in `docs/REGOLE.md`.
7. Chi gioca online deve avere le stesse carte: vanno aggiornati server e gioco insieme.

## Cambiare i numeri di una carta

Basta `cards.json`. Se cambi il **testo** ricordati dell'effetto, se cambi il **nome** cerca `has_name`.

## Aggiungere una regola configurabile

1. Una riga in `DEFAULT_RULES` (`core/duel.gd`), con il comportamento attuale come valore normale.
2. Usala nel motore con `rules.nome`.
3. Per la Modalità esperto: una riga in `NUMBERS` (`ui/expert.gd`).
4. Per l'online: i valori ammessi in `clean_rules` (`net/protocol.gd`), altrimenti il server la ignora.

## Aggiungere un avversario

```gdscript
extends "res://core/ai_agent.gd"

func _init() -> void:
    super()
    sacrifice = 0.6      # si butta anche negli scontri persi
```

Poi `duel.agents = [self, MioAvversario.new()]`.

## Aggiungere un evento

1. Nel motore: `await emit("nome", {"card": c})`.
2. Nel tavolo: un caso in `on_event`.
3. In `View.event` (`net/protocol.gd`) controlla che non riveli segreti.

## Aggiungere una canzone

1. L'mp3 in `assets/audio/songs/`.
2. Una riga in `GROUPS` (`ui/playlist.gd`): nome, tema, correzione di volume.
3. La correzione si misura con `ffmpeg -i file.mp3 -af ebur128 -f null -`: tutte puntano a -17 LUFS.

## Sostituire un effetto sonoro

Metti il file in `assets/audio/sfx/` con il nome indicato in [docs/AUDIO.md](../../docs/AUDIO.md). Nessun codice da cambiare.

## Rifare una partita con un errore

In debug, "Copia" mette negli appunti numero della partita, regole e registro. Nella Modalità esperto scrivi lo stesso numero, con gli stessi mazzi e regole, e rifai le stesse mosse.

## Due IA senza grafica

```gdscript
extends SceneTree

const Duel := preload("res://core/duel.gd")
const DB := preload("res://core/card_db.gd")
const AI := preload("res://core/ai_agent.gd")

func _initialize() -> void:
    var deck: Array = DB.builtin_decks().values()[0]
    var d := Duel.new(deck, deck, {"goal": 5}, 42)
    d.agents = [AI.new(), AI.new(true)]
    print("Vince: ", await d.run(), " al turno ", d.turn)
    quit()
```
