# Espansioni: cosa mettere qui dentro

Qui arrivano le carte nuove **prima** di entrare nel gioco. Il gioco non legge questa cartella: quando un'espansione è pronta, carte, immagini ed effetti vengono portati al loro posto e provati.

> Specifiche in rifinitura: si possono cambiare finché non entra la prima espansione.

Tutto ciò che metti qui resta **solo sul tuo PC**. Il progetto su GitHub è pubblico, quindi git ignora il contenuto della cartella, tranne questo file.

## Come organizzarla

Una cartella per ogni espansione, con il nome che vuoi:

```
expansions/
  nome-espansione/
    carte.json        le carte
    38_BLUE.webp      un'immagine per carta, col codice della carta
    38_RED.webp
    regole.md         solo se ci sono regole nuove
```

Vanno bene anche più file `.json` o `.md` nella stessa cartella.

## Il codice della carta

`numero_COLORE`: due cifre, trattino basso, colore in inglese maiuscolo. È uguale nel `.json` e nel nome dell'immagine.

| Colore | Si scrive | Primo numero libero |
|---|---|---|
| Blu | `BLUE` | `38_BLUE` |
| Rosso | `RED` | `38_RED` |
| Verde | `GREEN` | `38_GREEN` |
| Bianco | `WHITE` | `05_WHITE` |
| Viola | `PURPLE` | `08_PURPLE` |
| Nero | `BLACK` | `06_BLACK` |

- I numeri vanno da 01 a 99 per ogni colore: i codici dei mazzi usano due cifre.
- Un codice **già esistente** vuol dire che quella carta va sostituita. Se è voluto, scrivilo in `regole.md`.

## Il file .json

```json
{
  "38_BLUE": {
    "nome": "Nome della carta",
    "colore": "BLUE",
    "costo": 4,
    "valore": 7,
    "effetto": "Il testo dell'effetto, come sulla carta.",
    "note": "",
    "keywords": [],
    "rarita": "Non Comune"
  }
}
```

| Campo | Cosa scrivere |
|---|---|
| `nome` | Diverso da quello di ogni altra carta. **Conta nelle regole**: vedi sotto |
| `colore` | `BLUE`, `RED`, `GREEN`, `WHITE`, `PURPLE` o `BLACK`, uguale a quello del codice |
| `costo`, `valore` | Numeri interi da 0 in su, senza virgolette. Uguali a quelli sull'immagine |
| `effetto` | Il testo della carta. Se non ha effetto, la frase di colore |
| `note` | Chiarimenti sull'effetto. **Si leggono nel gioco**, sotto la carta ingrandita. Può restare vuoto: `""` |
| `keywords` | Nessuna, una o più tra: `"Adiacente"`, `"Blocco"`, `"Effimera"`, `"Supremazia"`, `"Vendetta"`. Una parola chiave nuova va spiegata in `regole.md` |
| `rarita` | `"Comune"`, `"Comune (2)"`, `"Non Comune"`, `"Rara"` o `"Segreta"`. `"Comune (2)"` esce il doppio nelle bustine della Storia. `"Segreta"` finora è solo delle Bianche e del Mietitore; nella Storia tutte le Nere escono come Segrete |

Salva il file in UTF-8, così le lettere accentate restano giuste. Dopo l'ultima carta e dopo l'ultimo campo non va la virgola.

### Il nome fa parte delle regole

Alcune carte cercano una parola nel nome delle altre: `Drago`, `Goblin`, `Lupo`, `Pinzimonio`, `Sogno`, `Squello`, `Terrore`, `Atelassyan`, `Zuundarya`, `.EXE`. Una carta nuova con una di queste parole riceve subito quei bonus. Se non lo vuoi, cambia nome.

## Le immagini

- Formato `.webp`, **697 × 1016 pixel**, come le carte attuali.
- La carta completa, con cornice, nome, costo, Valore e testo.
- Nome del file: il codice, per esempio `38_BLUE.webp`.
- La versione piccola per gli elenchi si crea da sola: non serve.

## Il file .md delle regole

Serve per le regole o le parole chiave nuove, e per gli effetti che il testo della carta non chiarisce del tutto. Va bene scriverlo in modo semplice. Per ogni effetto aiuta sapere:

1. **Quando succede:** quando si gioca la carta, quando si rivela, durante lo scontro, dopo lo scontro, o sempre finché è in campo.
2. **Su chi agisce:** solo le tue carte, quelle avversarie, tutte, quelle accanto.
3. **Quanto dura:** solo questo scontro, questo turno, finché resta in campo, tutta la partita.
4. **Chi sceglie**, e se è obbligatorio o si può rifiutare.
5. **Casi strani:** slot vuoti, Carte Vuoto, due copie della stessa carta in campo.

Quello che manca o si può leggere in due modi lo chiedo prima di programmarlo.

## Cosa succede quando un'espansione è pronta

1. Controllo di codici, nomi, campi e immagini.
2. Domande sugli effetti dubbi.
3. Carte in `data/cards.json`, immagini in `assets/cards/`, effetti in `core/effects.gd`.
4. Prove automatiche, partite simulate e controllo di quanto sono forti.
5. Server e gioco pubblicati insieme: per giocare online servirà la versione nuova.
