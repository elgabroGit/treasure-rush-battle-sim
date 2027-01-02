# Pannello amministratore

Serve a provare e bilanciare la [Storia](Storia.md) senza toccare il codice: prova ogni sfida, cambia avversari e bustine, e se il risultato convince lo pubblica per tutti.

File: [ui/admin.gd](../../ui/admin.gd) (il pannello), [net/tuning.gd](../../net/tuning.gd) (quali valori valgono), [core/story.gd](../../core/story.gd) (li applica e li controlla), [account/server.py](../../account/server.py) (li distribuisce).

## Come si apre
- **Sito:** [/admin/](https://treasurerushgame.elgabroweb.it/admin/), oppure Opzioni → Amministratore.
- **Gioco installato:** Opzioni → Amministratore, dal menu.

## Due password, due poteri

| Password | Dove vale | Cosa permette |
|---|---|---|
| Del gioco | Windows e Android | Provare tutto e usare le modifiche su quel dispositivo |
| Del server, scelta sulla VPS | Sito e gioco | Anche pubblicare per tutti |

Il codice del gioco è pubblico, quindi una password controllata lì dentro si può sempre aggirare. Per questo da sola non cambia niente per gli altri: **a decidere per tutti è solo il server**, che controlla la sua password a ogni accesso (8 tentativi ogni 15 minuti). In `ui/admin.gd` c'è solo un'impronta con sale. L'accesso al server dura 12 ore e finisce se il servizio riparte.

## Cosa si cambia

| Linguetta | Valori |
|---|---|
| Sfide | Token, passi, crescita del passo, carte in mano, Carte Vuoto, bravura (Facile, Normale, Spietata, Cheater), distrazione e mazzo dell'avversario. "Prova questa sfida" la fa giocare subito, con qualunque mazzo e volendo con il debug |
| Sfide, pulsante "Testuale" | Nome, luogo, testo prima della partita, testo dopo la vittoria e carta di ogni sfida. In fondo all'elenco ci sono anche inizio, finale e dono della Storia Segreta. Un testo lungo si rimpicciolisce da solo |
| Bustine | Per ogni fase, comprese quelle della Storia Segreta: carte sicure e pesi delle carte a sorpresa. Si può aprirne una, o 2000 per vedere le frequenze vere |
| Carte | Quanto spesso esce ogni carta, in tutte le fasi o in una sola. 100% è il normale, 0 vuol dire mai |

Le sfide della [Storia Segreta](Storia.md#la-storia-segreta) sono in fondo agli elenchi ("Ombra 1"...). Nella loro pagina un interruttore la apre su questo dispositivo anche a chi non ha vinto.

I nomi in oro sono i valori diversi dall'originale. Provare una sfida non tocca la caccia salvata.

## La linguetta "Scalata"

Regola la [Scalata](Scalata.md): bot accesi o spenti, punti, Token, bustine, negozio, Officina, tempo per un turno, tempo per bannare e per ritoccare il mazzo, la **ban list permanente** (elenco in alto e casella su ogni carta), le copie permesse delle altre e la lista della **Card Ban Phase**. Questi valori stanno solo sul server, quindi serve sempre la password della VPS e non c'è "Usa solo qui". Ha una storia delle pubblicazioni sua, separata da quella della Storia.

**Ricette più forti per ogni rank** (dalla 3.3.0, [ui/admin_recipes.gd](../../ui/admin_recipes.gd)): i mazzi che vincono di più da Bronzo a Maestro, con vittorie, sconfitte, chi li usa e come vanno contro le persone. Una tendina passa ai mazzi giocati dai BOT. Ogni ricetta si può copiare come codice o salvare tra i propri mazzi. Si contano i duelli dalla 3.3.0 in poi.

## La linguetta "Premi"

Nome, spiegazione e, per i premi della Scalata, quanto serve per averli. Nei testi `{n}` diventa quel numero. Sono valori come quelli della Storia (`prizes` in `net/tuning.gd`), ma il numero lo controlla il server: vale solo dopo "Pubblica per tutti". Chi ha già il premio non lo perde.

## La linguetta "Musica"

Per Duello Libero (con le stanze online), Scalata e Storia: quando partono le musiche "stai per vincere" e "stai per perdere", e se una Nera in campo rallenta la musica. I valori originali sono in [core/moods.gd](../../core/moods.gd); quelli pubblicati sono la voce `music` di `net/tuning.gd` e arrivano a ognuno quando torna al menu.

**Master Rule:** spenta, sono valori di partenza e il giocatore può cambiare dalle Opzioni quando parte la musica. Accesa, valgono per tutti e nelle Opzioni quelle scelte sono bloccate; le scelte di ognuno restano salvate e tornano quando la si spegne. Il rallentamento si decide sempre solo qui.

## La linguetta "Giocatori"

Chi si è registrato, chi gioca senza account e lo storico di tutte le partite: online, Scalata contro i bot, Duello Libero, Storia, tutorial. Un clic su una persona mostra solo le sue. Serve la password della VPS.

**Online adesso** (dalla 3.4.0), il riquadro verde in alto: quanti hanno il gioco aperto, con e senza account, quanti sono in duello o in ricerca nella Scalata e quanti nelle stanze. Con un clic si vede chi sono e dove, e quanti ospiti ci sono in ogni modalità. Si aggiorna ogni 10 secondi.

- Il gioco aperto manda `alive` ogni 30 secondi ([net/pulse.gd](../../net/pulse.gd)). Dopo 90 secondi senza notizie (`ALIVE_S`) è considerato chiuso. Un ospite è un numero a caso, nuovo a ogni avvio.
- Scalata e stanze le racconta il server di gioco (`_tell_live()` in `net/server.gd`, `internal_live`), quindi si vedono anche le versioni vecchie.
- Tutto resta in memoria in [account/people.py](../../account/people.py): niente nel database. In una scheda del browser nascosta il gioco è fermo, quindi dopo un po' non risulta online.

- **Vedi profilo** apre il profilo come lo vede il suo proprietario: anche le parti che nasconde agli altri (segnate "nascosto agli altri"), email, Token, Frammenti e nomi dei mazzi (`admin_profile`).
- **Impersona** fa entrare nel gioco al posto del giocatore (`admin_act`). In basso a destra resta la scritta "Torna amministratore", che riporta al pannello.
  - Quello che si fa vale davvero: partite, acquisti, mazzi e Storia sono suoi.
  - Dura al massimo 2 ore (`ACT_S`) e non può cambiare password ed email, né scaricare o eliminare l'account (`PERSONAL` in `account/server.py`).
  - Il giocatore non risulta "visto", e trova questi accessi nei dati che può scaricare.
  - L'accesso dell'amministratore e i suoi file non si toccano: `impersonate()` di `ui/main.gd` sposta mazzi e Storia in `user://impersona`, cancellata alla fine. Chiudendo il gioco si torna se stessi.
- **Modifica** apre la scheda del giocatore ([ui/admin_climber.gd](../../ui/admin_climber.gd)): rank, punti, record, Token, Frammenti, vinte e perse, premi e copie di ogni carta. I premi della Scalata seguono i numeri (bustine aperte, carte sbriciolate...): alzandoli arrivano, abbassandoli sotto la soglia si tolgono. Serve per le prove, anche online. Se non ha mai giocato la Scalata la si può far iniziare da lì. Si manda solo ciò che cambia, e il server tiene le ultime 20 versioni: "Annulla l'ultima modifica" torna indietro di una, compresi i duelli giocati dopo. Una carta tolta esce anche dai mazzi.
- **Azzera Scalata e premi**, dentro la scheda di "Modifica": il giocatore torna come se non avesse mai giocato la Scalata e perde tutti i premi (`admin_climber_reset`). Si può annullare. La Storia non si tocca: se l'ha già vinta, la sua stella torna al prossimo salvataggio. Per evitarlo si azzera anche quella.
- **Azzera Storia** (dalla 3.2.12), accanto: carte, sfide, record e campagne da capo, Storia Segreta compresa, senza le due stelle e il premio finale (`admin_climber_story`). La Scalata resta. Si può annullare. Sul server resta una Storia vuota con un numero di salvataggio più nuovo: così ogni dispositivo la riceve invece di rimandare la sua copia, e chi sta giocando viene interrotto. Se un dispositivo ha progressi fatti senza connessione, il gioco chiede quale Storia tenere. Dalla 3.4.1 spegne anche l'interruttore "Storia Segreta aperta su questo dispositivo", qui e sul dispositivo che riceve la Storia azzerata: così la Discesa torna nascosta.
- **Elimina account**, in rosso, toglie per sempre un giocatore con mazzi, Storia e Scalata. Chiede conferma e non si annulla. Le sue partite restano nello storico degli avversari, senza nome; quelle tra due account eliminati non si mostrano.
- "DA CONTROLLARE" segna chi ha scritto una parola vietata e dice dove: nomi, descrizione, città, carta preferita, mazzi. Agli altri giocatori quei testi arrivano già con gli asterischi. **Copri le parole** li cambia per sempre; il nome utente no, perché serve per entrare.

- Di chi non ha un account si conosce solo l'**indirizzo IP**. Non è una persona: in una casa lo condividono in tanti, e il telefono lo cambia spesso.
- È un dato personale: si cancella da solo dopo 90 giorni (`KEEP` in `account/people.py`) ed è dichiarato in `web/privacy.html`. Di chi ha un account l'IP non si salva.
- Le partite contro il computer le racconta il gioco (`played` in `net/account.gd`), dalla versione 2.26 e solo con la connessione. Non danno premi, quindi il server si fida.

### Copie del database

Ogni volta che si entra con la password del server, `copy_db()` di `account/server.py` salva una copia di tutto il database. Ne restano 5: la nuova diventa la 1, le altre scorrono, la più vecchia sparisce. Le singole operazioni non ne fanno. Nel messaggio in basso della linguetta si legge quando è stata fatta l'ultima, o se non è riuscita.

Con la password del gioco installato non si parla con il server, quindi niente copia: si fa appena una linguetta chiede la password del server, cioè sempre prima di poter cambiare qualcosa.

Per rimetterne una, sulla VPS: `sudo treasure-copie` le elenca, `sudo treasure-copie 2` rimette la seconda.

### Parole vietate

Il terzo elenco della linguetta: le parole rifiutate nei nomi e coperte nella chat. `parola` blocca solo quella, `parola*` anche ciò che comincia così, `*parola*` anche se è dentro un'altra. Le varianti come "p4rola" o "paaarola" si riconoscono da sole. Si possono togliere anche le voci di partenza. Vale subito per i nomi, entro 5 minuti per la chat. [Come funziona](Account.md#parole-vietate).

## Quali valori valgono
Il pannello lavora su una **bozza**. Fuori dal pannello la Storia usa, in ordine:

1. i valori "solo qui", se ci sono (`user://regole_locali.json`)
2. quelli pubblicati per tutti, tenuti in memoria per quando manca la connessione (`user://regole_pubblicate.json`)
3. quelli originali

Si salvano **solo le differenze** dall'originale:

```json
{"stages": {"4": {"goal": 6}}, "phases": {"0": {"Rara": 40}}, "cards": {"all": {"23_BLUE": 50}, "3": {"23_BLUE": 0}}}
```

`Story.clean()` scarta tutto ciò che non riconosce o che esce dai limiti: un dato rovinato non può bloccare il gioco. Le bustine già decise e i duelli in pausa restano com'erano; i valori nuovi valgono dalla prossima bustina e dalla prossima sfida. Le versioni fino alla 2.5 ignorano le pubblicazioni.

Il server conserva le pubblicazioni precedenti: "Annulla pubblicazione" torna a quella prima.
