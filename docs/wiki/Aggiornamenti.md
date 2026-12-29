# Aggiornamenti

File: [ui/updater.gd](../../ui/updater.gd), [data/version.json](../../data/version.json).

Ogni versione pubblicata su GitHub contiene tre file: lo zip per Windows, l'APK per Android e `versione.json`, con numero, novità e impronte dei file.

```mermaid
flowchart TB
    A["Avvio: leggi versione.json<br/>dell'ultima pubblicazione"] --> B{"Numero più alto<br/>del mio?"}
    B -- no --> Z["Niente"]
    B -- sì --> C["Avviso nel menu"]
    C -- Android --> D["Si apre lo scaricamento<br/>installa il telefono"]
    C -- Windows --> E["Scarica lo zip"]
    E --> F{"Impronta giusta?"}
    F -- no --> G["Butta via e avvisa"]
    F -- sì --> H["Installa e riavvia"]
```

Senza rete non dice nulla: si gioca lo stesso.

## Come fa un programma a sostituire sé stesso

Su Windows un programma aperto non si può sovrascrivere. Quindi lo fa quello **nuovo**:

1. Il vecchio avvia il nuovo con `--installa=<percorso del vecchio>` e si chiude.
2. Il nuovo copia sé stesso **accanto** al vecchio e controlla la copia.
3. Aspetta che il vecchio sia chiuso, poi scambia i file con una rinomina.
4. Avvia il gioco dalla posizione giusta.

Se qualcosa va storto prima del punto 3, il vecchio gioco è ancora intero. Mazzi e impostazioni stanno altrove e non vengono toccati.

## Cautele

- `clean()` accetta solo un `versione.json` scritto come previsto: niente percorsi strani nei nomi dei file.
- L'impronta SHA-256 scopre i file rovinati.
- Prima di scaricare si prova a scrivere nella cartella del gioco, per non scoprirlo dopo 150 MB.
- Su Android il telefono accetta solo aggiornamenti firmati con la stessa chiave.
