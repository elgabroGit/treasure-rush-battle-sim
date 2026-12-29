# Wiki di Treasure Rush

Qui è descritto **come è fatto il gioco**: prima la logica generale, poi ogni parte e ogni file.
È pensata per chi vuole capire questo progetto o prenderne spunto per un altro gioco di carte.

- **Gioca nel browser:** https://treasurerushgame.elgabroweb.it
- **Scarica per Windows o Android:** [ultima versione](https://github.com/elgabroGit/treasure-rush-battle-sim/releases/latest)

## Il gioco in un minuto

Due giocatori, tre slot a testa, un segnalino al centro. Ogni turno si pesca, si posano carte coperte pagando Token, si rivelano, e slot per slot vince il Valore più alto. Chi vince uno scontro tira il segnalino verso di sé. Vince chi lo porta fino al proprio traguardo.

Regole in video, da 2:00 a 5:05: [regolamento di Treasure Rush](https://youtu.be/CLL1CvJ3qtE?t=120). Nel gioco: "Come si gioca".

## La logica in un minuto

```mermaid
flowchart LR
    M["Motore<br/>core/duel.gd<br/><i>conosce le regole</i>"]
    E["Effetti<br/>core/effects.gd<br/><i>conosce le carte</i>"]
    A["Agenti<br/><i>decidono: persona, IA, rete</i>"]
    O["Osservatore<br/><i>mostra: tavolo, server, controlli</i>"]
    M -- "cosa fa questa carta?" --> E
    M -- "cosa giochi?" --> A
    M -- "è successo questo" --> O
```

Il **motore** porta avanti la partita. Quando serve sapere cosa fa una carta chiede agli **effetti**; quando serve una decisione chiede a un **agente**; quando succede qualcosa lo racconta all'**osservatore**. Non sa se sta giocando una persona, un computer o qualcuno dall'altra parte del mondo: per lui è uguale.

Tutto il resto del progetto si appoggia a questo schema.

## Da dove cominciare

| Vuoi... | Leggi |
|---|---|
| Capire il disegno generale | [Architettura](Architettura.md), poi [Pattern usati](Pattern.md) |
| Capire come procede una partita | [Il motore](Motore.md) |
| Capire o scrivere l'effetto di una carta | [Gli effetti](Effetti.md) e il [Catalogo delle carte](Catalogo.md) |
| Migliorare il computer | [Agenti e IA](Agenti-e-IA.md) |
| Cambiare ciò che si vede | [Il tavolo](Tavolo.md), [Carte, effetti visivi e 3D](Carte-e-3D.md), [Shader](Shader.md) |
| Capire l'online | [Panoramica dell'online](Online.md), poi [Server di gioco](Server.md) e [Account](Account.md) |
| Sapere a cosa serve un file | [Indice dei file](File.md) |
| Aggiungere qualcosa | [Ricette](Ricette.md) |
| Fare un gioco tuo | [Usarlo per un altro gioco](Altro-gioco.md) |
| Capire una parola | [Glossario](Glossario.md) |

Le regole applicate, carta per carta, stanno in [docs/REGOLE.md](../../docs/REGOLE.md).
