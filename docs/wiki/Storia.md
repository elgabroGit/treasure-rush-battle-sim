# Modalità Storia

File: [core/story.gd](../../core/story.gd) (regole e salvataggio), [data/story.json](../../data/story.json) (testi e mazzi), [ui/story.gd](../../ui/story.gd) (schermate). Si gioca solo contro il computer, senza account.

## Come funziona

```mermaid
flowchart LR
    I["Presentazione"] --> B["5 bustine"]
    B --> S["Scegli 10 carte<br/>15 + 10 = 25"]
    S --> L["Scala: sfida n"]
    L --> D["Duello"]
    D -- "sconfitta: riprova" --> L
    D -- "vittoria" --> P["Bustina premio"]
    P --> L
    D -- "vinta la 21" --> F["Finale"]
```

La fase attuale sta in `phase`: `intro`, `packs`, `draft`, `ladder`, `reward`, `end`. `show_phase()` di `ui/story.gd` mostra la schermata giusta.

- Il mazzo è sempre di **25 carte esatte**, scelte tra quelle possedute. `problem()` dice perché un mazzo non va bene.
- Perdere non toglie nulla: si riprova quante volte si vuole.
- Le carte scartate nella prima scelta restano nella collezione.

## Le bustine

Cinque carte diverse: tre Comuni, una Non Comune e una a sorpresa.

| Carta a sorpresa | Probabilità |
|---|---|
| Non Comune | 72% |
| Rara | 25% |
| Segreta (le Bianche) | 3% |

- A parità di rarità ogni carta ha la stessa probabilità. Le "Comune (2)" valgono doppio, perché esistono in doppia copia.
- Non escono carte di cui si hanno già tutte le copie giocabili.
- Rodolfo e le Carte Vuoto non si trovano.
- **Il contenuto si decide e si salva prima di aprire la bustina.** Chiudere il gioco non serve a cambiarlo.

## La scala

`rules(n)` prepara le regole del duello. Crescono tutte insieme:

| Sfida | Token a testa | Passi per vincere | Il passo cresce ogni |
|---|---|---|---|
| 1-3 | 10-12 | 3 | 10 turni |
| 4-6 | 13-15 | 4 | 8 turni |
| 7-9 | 16-18 | 5 | 6 turni |
| 10-12 | 19-21 | 6 | 5 turni |
| 13-15 | 22-24 | 7 | 4 turni |
| 16-18 | 25-27 | 8 | 3 turni |
| 19-20 | 28-29 | 9 | 2 turni |
| 21 | 30 | 10 | turno |

I primi 15 avversari prendono i temi dai mazzi di base, quasi tutti ritoccati per reggere i Token in più. Gli ultimi 6 sono i boss, e solo gli ultimi tre hanno una o due Bianche.

I mazzi sono stati scelti con un simulatore: un giocatore finto apre le bustine, compone il mazzo e affronta il computer. Un giocatore bravo vince circa 8 volte su 10 all'inizio, una su due a metà e una su tre alla fine.

## Salvataggio

`user://storia.json`. Si scrive un file temporaneo e poi lo si rinomina, così un'interruzione non lascia un salvataggio a metà. Un file illeggibile viene messo da parte come `.rovinato` e si ricomincia. La vittoria si salva appena il duello finisce (segnale `ended` di `duel_screen.gd`), prima della schermata "Vittoria".

## Cambiare la storia

Testi, nomi, mazzi, passi (`goal`) e crescita (`grow`) sono in `data/story.json`: per ritoccarli non serve toccare il codice. `face` è la carta mostrata come ritratto. Poi lancia `tests/story_test.gd`, che controlla mazzi e regole di tutte le sfide.
