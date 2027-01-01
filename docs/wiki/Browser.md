# Versione browser

https://treasurerushgame.elgabroweb.it

È lo stesso progetto, esportato per il Web. Cambiano poche cose, tutte per limiti dei browser.

| Limite | Soluzione | Dove |
|---|---|---|
| L'audio è bloccato finché non si tocca la pagina | Una pagina iniziale con il pulsante "Gioca" | [web/index.html](../../web/index.html) |
| Tutto il gioco va scaricato prima di partire | Le canzoni restano fuori dal pacchetto e si scaricano quando servono | [ui/web_deck.gd](../../ui/web_deck.gd) |
| La lettura degli appunti non è affidabile | Una finestra in cui incollare il codice del mazzo | `ui/deck_editor.gd` |
| Un gioco nel browser non si chiude e non si aggiorna da solo | Niente "Esci" e niente avvisi: la pagina è sempre l'ultima versione | `ui/main.gd`, `ui/updater.gd` |
| Il telefono può essere in verticale | Avviso "Gira il telefono" e schermo intero dove è permesso | `web/index.html` |

Il pacchetto usa la versione di Godot **senza thread**: va un po' più piano, ma non chiede impostazioni speciali al sito.

## La pagina

`web/index.html` è un modello: durante l'esportazione Godot riempie le parti con il dollaro (`$GODOT_CONFIG`...). La pagina:

1. mostra titolo e pulsante
2. al clic sblocca i due lettori musicali
3. controlla che il browser sia adatto
4. scarica il gioco con una barra
5. sfuma e lascia il posto al gioco

Quando la scheda viene nascosta, la musica si mette in pausa.

`web/privacy.html` spiega quali dati si conservano, `web/termini.html` le regole del servizio, `web/crediti.html` chi ha fatto cosa e con quale IA.

## Il ponte con JavaScript

`WebDeck` parla con gli elementi audio della pagina tramite `JavaScriptBridge`. Un dettaglio da ricordare: la funzione data al browser va tenuta in una variabile, altrimenti Godot la elimina e il browser chiama qualcosa che non c'è più.

## Anteprima dei link, icona e Google

- `web/anteprima.jpg` è l'immagine che WhatsApp, Instagram e gli altri mostrano quando si condivide il link. La indicano le righe `og:` di `web/index.html`, con l'indirizzo completo.
- `web/favicon.ico` e `web/icona-192.png` sono l'icona della scheda, ricavata da `icon.png`.
- Le tre immagini si rifanno con `python tools/make_web_images.py` (servono Pillow e Chrome). Le carte dell'anteprima si scelgono in `CARDS`.
- `web/robots.txt` e `web/sitemap.xml` dicono ai motori di ricerca quali pagine leggere. Il gioco è disegnato in un riquadro che Google non sa leggere: contano solo i testi della pagina iniziale.
- `web/.gdignore` impedisce a Godot di mettere questi file nel pacchetto del gioco.
- `web/google….html` dimostra a Google Search Console che il sito è nostro: va lasciato lì, altrimenti la verifica scade.
