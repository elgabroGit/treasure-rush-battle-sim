# Carte, effetti visivi e vista 3D

## Una carta: `card_view.gd`

File: [ui/card_view.gd](../../ui/card_view.gd).

**L'idea centrale:** due nodi uno dentro l'altro.

- Il nodo esterno è la **posizione sul tavolo** e l'area cliccabile. Si muove con `go()`.
- `body`, dentro, fa **salti, scatti e rotazioni**.

Così una carta può scattare in avanti mentre si sta ancora spostando, e la zona da cliccare resta ferma quando la carta si alza sotto il mouse.

| Funzione | Effetto |
|---|---|
| `show_face`, `show_back`, `flip_to` | Fronte, retro, rotazione |
| `go`, `place`, `hold_at` | Muoviti lì, mettiti lì, segui il dito |
| `show_state` | Valore attuale, sconfitta, annullata, Vuoto |
| `show_value`, `show_tag`, `outline` | Numero, etichetta, cornice colorata |
| `lunge`, `charge`, `flash`, `burn` | Scatto, carica, lampo, dissoluzione |

### Clic, trascinamento o lettura?

Lo stesso gesto può voler dire tre cose:

| Cosa fai | Diventa |
|---|---|
| Premi e rilasci | Clic (`clicked`) |
| Ti sposti di oltre 14 punti | Trascinamento (`drag_moved`, `drag_dropped`) |
| Tieni il dito fermo 0,4 secondi | Lettura in grande (`inspected`), solo col tocco |
| Trascini, ma lasci vicino a dove hai preso | Vale ancora come clic: la mano era scivolata |

## Gli effetti: `fx.gd`

File: [ui/fx.gd](../../ui/fx.gd). Uno strato sopra il tavolo. Ogni effetto crea i suoi nodi e li elimina da solo quando finisce.

| Funzione | Cosa fa |
|---|---|
| `burst`, `embers`, `gather`, `bolt` | Particelle: scoppio, braci, energia che converge, scia |
| `impact`, `shield`, `beam` | Stella d'impatto, cupola della Vuoto, raggio |
| `shockwave`, `cosmic` | Deformano lo schermo |
| `dim`, `popup`, `banner` | Oscurano, scritta volante, scritta grande |
| `shake` | Un numero: finché non torna a zero, il tavolo trema |

Le esplosioni controllano `Settings.on(...)`: gli effetti spenti non vengono creati.

## La vista 3D

File: [ui/table3d.gd](../../ui/table3d.gd) e [shaders/table3d.gdshader](../../shaders/table3d.gdshader).

Non ci sono modelli 3D. Il tavolo si disegna **in 2D come sempre**, ma su due superfici nascoste. Poi uno shader le mostra in prospettiva.

```mermaid
flowchart LR
    A["stage<br/>tavolo, slot"] --> G["superficie ground"]
    B["cards<br/>carte in campo"] --> T["superficie top"]
    G --> S["shader table3d"]
    T --> S
    S --> V["schermo"]
    M["mouse"] -- "unproject" --> G
    M -- "unproject" --> T
```

**Vantaggio:** tutte le animazioni 2D funzionano senza modifiche.

### Due sistemi di coordinate

- **Tavolo:** dove stanno i nodi
- **Schermo:** dove si vedono

`project()` va dal tavolo allo schermo, `unproject()` fa il contrario. Nel tavolo, `_at(punto)` e `_c(carta)` traducono solo se serve: gli effetti le usano sempre e funzionano in entrambe le viste.

### Come lavora lo shader

Per ogni punto dello schermo segue lo sguardo fino al tavolo e disegna, dal basso:

1. il bordo del tavolo, a strisce, per dare spessore
2. il tavolo
3. l'ombra delle carte, spostata e sfumata
4. il bordo delle carte
5. le carte, 12 unità più in alto

La matematica è scritta due volte, nello shader e in `table3d.gd`: **vanno cambiate insieme**, altrimenti si clicca fuori posto.

### I clic

Chi clicca tocca un'immagine, non i nodi veri. `_gui_input` traduce il punto e consegna il clic alla superficie giusta. Quella su cui è iniziata la pressione riceve tutto fino al rilascio, così un trascinamento non si spezza.

La mano resta fuori dal 3D: piatta e leggibile. Quando una carta passa dalla mano al tavolo cambia contenitore, e `_view` la fa ripartire dal punto in cui la si vedeva.
