# Catalogo delle carte

Pagina creata da [tools/make_wiki_cards.py](../../tools/make_wiki_cards.py): non modificarla a mano.

L'ultima colonna dice in quali funzioni di [core/effects.gd](../../core/effects.gd) compare la carta (vedi [Gli effetti](Effetti.md)). Un trattino vuol dire che nessuna funzione la nomina: è una carta senza effetto, oppure le basta una parola chiave.

## Blu (37)

| Codice | Nome | Costo | Valore | Testo | Dove agisce |
|---|---|---|---|---|---|
| `01_BLUE` | Cucciolo di Lupo Armato | 1 | 2 | Un carinissimo cucciolo di lupo. E' pronto alla battaglia. | - |
| `02_BLUE` | Feroce Lupo da Battaglia | 4 | 12 | Il valore della creatura alla tua destra diminuisce di 5. | `value` |
| `03_BLUE` | Ulfur Bestia del Gelo | 12 | 20 | Se questa carta perde lo scontro, aumenta il valore delle altre carte "Lupo" di 5. | `after_fight` |
| `04_BLUE` | Guntrox Golem dell'Avarizia | 0 | 6 | **Effimera.** Ruba 2 Token all'avversario se questa carta viene sconfitta. | `after_fight` |
| `05_BLUE` | Formicidae | 10 | 10 | Scambia di posizione due carte qualsiasi (inclusa questa), in qualsiasi slot di qualsiasi giocatore. | `on_reveal` |
| `06_BLUE` | Delfino Tattico Nucleare | 4 | 3 | Rivela tutte le carte coperte, anche avversarie. Puoi riposizionare le carte prima dei combattimenti. | `on_reveal` |
| `07_BLUE` | Squello | 1 | 2 | Aumenta di 1 il Valore se hai giocato un'altra carta Blu. | `value` |
| `08_BLUE` | Difensore di Atelassyan | 3 | 3 | Questo guerriero marino protegge la città di Atelassyan con il suo tridente e potenti getti d'acqua incandescente. | - |
| `09_BLUE` | Narvalo della tribu' del sud | 10 | 5 | Puoi giocare dagli scarti gratuitamente una carta Blu al posto di questa. Questa carta viene scartata. | `on_reveal` |
| `10_BLUE` | Canocchiacentauro Galachron | 15 | 18 | Puoi attaccare tutti e tre i nemici con questa carta. Scartata a fine round. | `extra_attacks` |
| `11_BLUE` | Meta Lupo Nero | 2 | 3 | Un piccolo Metalupo nero del Nord. | - |
| `12_BLUE` | Corsaro Sbronzo | 4 | 5 | La pirateria e' un reato, ma ero troppo sbronzo per rispettarla. | - |
| `13_BLUE` | Lupo a 7 Code di Frenzhya | 5 | 7 | Le leggende narrano che questo leggendario lupo possa riportare sul loro cammino gli avventurieri sperduti. | - |
| `14_BLUE` | Re di Atelassyan | 6 | 8 | Il Re di Atelassyan non scende mai in campo. Quando succede, gli oceani interrompono i loro moti naturali in segno di rispetto. | - |
| `15_BLUE` | Falco del Rude Nord | 1 | 1 | Se batti la carta davanti, puoi ripescare subito una carta a scelta dagli scarti. | `after_fight` |
| `16_BLUE` | Maestra di Squelli | 2 | 2 | Ogni "Squello" guadagna 2 di Valore. | `value` |
| `17_BLUE` | Grande Mago Jack | 5 | 2 | **Supremazia.** Tutte le carte "Atelassyan" ottengono [Supremazia]. | `supremacy` |
| `18_BLUE` | Una Letterale Papera | 8 | 4 | Scegli una qualsiasi carta nel tuo mazzo e piazzala in uno slot libero senza pagare costi. | `on_reveal` |
| `19_BLUE` | Cavaliere Nero | 7 | 10 | Fermo alla fine dei tempi, i Cavalieri Neri difendono un Re privo di senno e non morto. Una fiamma, riemerge dalle ceneri. | - |
| `20_BLUE` | Contabile Fantasma | 4 | 2 | Seleziona una carta dal mazzo o dagli scarti ed evocala in uno slot vuoto per 1 Token. | `on_reveal` |
| `21_BLUE` | Eroe di Falconia | 5 | 9 | Sacrificò ogni cosa per arrivare allo status di divinità. Amato da molti, odiato dai giusti. | - |
| `22_BLUE` | Il Maresciallo | 4 | 6 | Si è allenato duramente per raggiungere questi risultati. Odia chi è troppo secco. Campione di saluti romani zavorrati. | - |
| `23_BLUE` | Judas dal pianeta Terra | 10 | 5 | Guadagna 10 Valore per ogni carta Blu e Verde in campo. | `value` |
| `24_BLUE` | L'Eroe | 3 | 4 | Condurra' il suo gruppo per 1000 avventure, sperando di sopravvivere anche la 1001esima. | - |
| `25_BLUE` | MalwareByte .EXE | 2 | 4 | Il difensore digitale per eccellenza. Non c'è Trojan che tenga. | - |
| `26_BLUE` | Mr. President | 20 | 0 | Tutte le carte dell'avversario in campo sono rimosse dalla partita. Questa carta non vince combattimenti. | `adjust_result`, `can_hit`, `on_reveal` |
| `27_BLUE` | Phergonex Drago Bianco di Terrore | 12 | 18 | Il picco delle sfide nei ghiacci. Si dice difenda un tesoro antico migliaia di anni. | - |
| `28_BLUE` | Principessa Lyra di Atelassyan | 5 | 1 | Se batti una carta Vuoto, recupera tutti i tuoi Token spesi e le carte scartate. | `after_fight` |
| `29_BLUE` | Sharknite | 6 | 7 | Hai mai sentito parlare di potenza estrema del vento, e squali assassini? Ecco a te. | - |
| `30_BLUE` | Skerwalash Terrore Sottomarino | 10 | 15 | Nel punto più profondo dei mari, alberga questo mostro leggendario. Si nutrira' di qualsiasi cosa lo affronti. | - |
| `31_BLUE` | Sommergatto | 2 | 2 | Puoi vivere avventure in fondo al mare, cercare tesori, e trovare anche da mangiare! Che vuoi di più? | - |
| `32_BLUE` | Vaelor di Zuundarya | 5 | 5 | Annulla l'effetto della carta avversaria di fronte; il suo Valore diventa uguale a quello di Vaelor per lo scontro. | `silenced` |
| `33_BLUE` | Val'Kes'Tar l'Archilich | 13 | 17 | Il responsabile della fine di Zuundarya. Distrusse ogni traccia di magia Divina per raggiungere i suoi scopi. | `cost` |
| `34_BLUE` | Vulgaarnaard Urla Draghi | 7 | 7 | Il Guerriero che poteva combattere draghi con il solo potere delle urla! (+10 Valore contro ogni carta con "Drago" nel nome) | `value` |
| `35_BLUE` | Wulfred Flagello dei Lupi | 13 | 22 | Se Val'Kes'Tar è già in campo dal tuo lato, il costo di questa carta è ridotto a 6. | `cost` |
| `36_BLUE` | Vyxion il Grande Arcimago Blu | 17 | 10 | Avanza il segnalino di vittoria automaticamente di uno, prima del combattimento. | `on_reveal` |
| `37_BLUE` | Commodoro Pomodoro | 5 | 6 | Tutte le carte BLU ottengono [Supremazia] per un turno. | `on_reveal` |

## Rosse (37)

| Codice | Nome | Costo | Valore | Testo | Dove agisce |
|---|---|---|---|---|---|
| `01_RED` | Panda Corno di Fuoco | 4 | 4 | **Adiacente.** Le tue carte Adiacenti guadagnano +1 Valore per il round. | `value` |
| `02_RED` | Djiin-Tech .EXE | 3 | 4 | Esprimi un desiderio? > Sì > No | - |
| `03_RED` | Triassick Jack | 8 | 11 | +9 Valore se hai almeno 3 Token non utilizzati. | `value` |
| `04_RED` | Piparguta | 5 | 5 | Puoi ricaricare la Pila del Vuoto con 3 Carte Vuoto. | `on_reveal` |
| `05_RED` | Tigre del Sogno | 3 | 2 | +2 Valore per ogni Carta Vuoto scartata. | `value` |
| `06_RED` | Shenlong del Sogno | 6 | 6 | Le tue Carte Vuoto in questo round hanno Valore 5. | `on_reveal` |
| `07_RED` | Soldato Semplice Goblin | 1 | 1 | **Adiacente.** +2 Valore se un altro Goblin è Adiacente. | `value` |
| `08_RED` | Magmahound | 3 | 3 | I Segugi di Magma proteggono i vulcani dai cercatori di zolfo, seria minaccia per l'ecosistema di Zuundarya. | - |
| `09_RED` | Pinzimonio | 1 | 1 | Non fargli del male ti prego. | - |
| `10_RED` | Pinzimonio Esasperato | 4 | 7 | **Adiacente.** I tuoi Pinzimonio Adiacenti guadagnano +5 Valore. | `value` |
| `11_RED` | Pinzimonio Mefitico | 2 | 3 | Il risultato di 10 anni di pranzi di Natale al sud. | - |
| `12_RED` | Lucertola Piritica | 4 | 6 | Non lasciare mai vicino a fonti infiammabili, in spazi chiusi. Tenere lontano dalla portata dei bambini. | - |
| `13_RED` | Tartaruga del Sogno | 5 | 7 | Achille correva due volte più veloce della tartaruga. Eppure, entrambi dovevano fermarsi per dormire. | - |
| `14_RED` | Hob Goblin con Archibugio | 6 | 8 | Qualcuno ha studiato. Prendendo una laurea, adesso i Goblin sanno fabbricare armi da fuoco. | - |
| `15_RED` | Fabbricante di Maschere | 3 | 1 | Le carte Sogno e Vuoto guadagnano 3 di Valore per ogni carta Rossa in campo. | `value` |
| `16_RED` | Pinzimonio Ultraistinto | 4 | 3 | Guadagna 4 di Valore per ogni Pinzimonio dal tuo lato del campo. | `value` |
| `17_RED` | Canguro del Sogno | 6 | 4 | Scambia di posto una tua Carta Vuoto con una carta dell'avversario. (Si risolve in Rivelazione, a carte scoperte.) | `on_reveal` |
| `18_RED` | Gorilla del Sogno | 7 | 5 | Le altre carte Sogno guadagnano +5 Valore. | `value` |
| `19_RED` | Serpente del Sogno | 3 | 3 | Puoi girare a faccia in giù una carta: è considerata una Carta Vuoto a tutti gli effetti per questa partita. | `on_reveal` |
| `20_RED` | Chimera del Sogno | 10 | 12 | **Adiacente.** Scambia una carta della tua mano con questa carta; le carte Adiacenti sono considerate Carte Vuoto per questo round. | `on_reveal` |
| `21_RED` | Armatura del Berserker | 7 | 10 | Al cavaliere nero fu portato via tutto. Nonostante la differenza, è della stessa speme dell'eroe di Falconia. | - |
| `22_RED` | Flame l'Ornitorinco | 3 | 6 | Un ornitorinco? ... FLAME L'ORNITORINCO!? | - |
| `23_RED` | Cybeast .EXE | 4 | 6 | Il primo della sua specie. Nato da un deploy andato male, direttamente in produzione. Sempre provare prima in staging. | - |
| `24_RED` | Gogogatto | 2 | 3 | Abbiamo fatto un gatto, ma ha bisogno di olio, potenziometri, induttori, bobine, diodi zener, relè, memorie EEPROM, un buzzer e un piccolo giroscopio! | - |
| `25_RED` | Il Macellaio | 4 | 7 | **Effimera.** Puoi spendere da 1 a 3 Token aggiuntivi. Li perdi per sempre. Per ogni Token speso in questo modo questa carta ottiene +4 Valore. | `on_pay` |
| `26_RED` | Kida Tanaka | 8 | 3 | Vinci il combattimento solo se l'avversario ha un Valore maggiore del tuo. | `adjust_result` |
| `27_RED` | Monaco delle Sabbie | 2 | 4 | Le tradizioni hanno portato questo monaco a combattere e rimanere saldo ai suoi principi. Resiste nel deserto per 20 giorni senza cibo né acqua. | - |
| `28_RED` | Mecha d'Assalto Desertico Goblin | 5 | 6 | Disegnato e progettato dai Goblin, per i Goblin! | - |
| `29_RED` | Pinnacolo di Determinazione | 4 | 2 | Aggiungi Valore a questa carta pari a ogni scarto tuo e dell'avversario. | `value` |
| `30_RED` | Rodolfo | 1 | 30 | **Effimera.** Quando giochi questa carta perdi permanentemente 10 Token. | `on_pay` |
| `31_RED` | Sun Ji Zoo Mago High-tech | 5 | 5 | Se già in campo, puoi evocare tutte le carte .EXE a costo 0. | `cost` |
| `32_RED` | Volmaks Drago Rosso di Terrore | 12 | 18 | La fine di un viaggio per salvare la città. Volmaks regna da 10000 anni su Zuundarya ormai. Fermalo. | - |
| `33_RED` | Meelena di Zuundarya | 9 | 10 | Puoi decidere di far combattere Meelena in ogni combattimento al posto delle tue altre carte, mantenendo sempre il suo Valore. Nei combattimenti di Meelena il segnalino può solo avanzare verso di te, mai retrocedere: se perde, non succede nulla. Lo scontro frontale nel suo slot deve comunque farlo lei. | `substitute` |
| `34_RED` | Vampiro Futuro .EXE | 7 | 7 | Un programma di attacco studiato dai maghi High-Tech per infiltrarsi nelle reti corporative. | - |
| `35_RED` | Xenivorn del Pianeta Pleum | 15 | 10 | Guadagna 15 Valore per ogni carta Rossa in campo. | `value` |
| `36_RED` | Panthamimius | 20 | 10 | Ogni tua carta in campo diventa Bianca. | `colour` |
| `37_RED` | Ad Block .exe | 7 | 8 | **Effimera.** Se questa carta vince lo scontro con la carta avversaria, tutti gli slot del nemico vanno in [Blocco]. Rimuovi questa carta dopo avere vinto lo scontro. | `after_fight` |

## Verdi (37)

| Codice | Nome | Costo | Valore | Testo | Dove agisce |
|---|---|---|---|---|---|
| `01_GREEN` | Duustan Imperatore Rettile | 5 | 8 | Il temibile Duustan combatte fino a dodici guerrieri in simultanea. Niente può eguagliare la sua furia cieca. | - |
| `02_GREEN` | Ridente Capo Goblin | 3 | 0 | **Supremazia.** La carta alla tua destra ottiene Supremazia. | `supremacy` |
| `03_GREEN` | Consiglio del Saggio | 0 | 1 | **Adiacente.** Le tue carte Adiacenti guadagnano +3 Valore. | `value` |
| `04_GREEN` | Bastardo di Strada | 5 | 0 | Copia effetto e Valore della carta più a destra. | `prepare` |
| `05_GREEN` | Tuuk il Prode | 2 | 3 | Un giovane roditore alato pronto all'avventura! Chissà cosa lo aspetta... | - |
| `06_GREEN` | Roditore Distruttore di Massa | 0 | 0 | Aggiungi 1 Valore per ogni Token speso per giocare questa carta. | `on_pay` |
| `07_GREEN` | Giovane Cacciatore del Bosco | 1 | 2 | Puoi spendere un Token aggiuntivo per aumentare il Valore di 1. | `on_pay` |
| `08_GREEN` | Rhododendron | 3 | 3 | Un Treant nella foresta Dorata. Attacca ogni intruso facendo crescere liane e rovi dal suo corpo. | - |
| `09_GREEN` | Guardiano della Soglia | 4 | 3 | **Blocco.** Scegli uno slot sul campo. Il prossimo turno quello slot va in Blocco. | `on_reveal` |
| `10_GREEN` | Bashoon | 12 | 12 | La creatura sconfitta da questa carta è rimossa dalla partita. Aumenta il Valore di 1 per ogni scarto nemico. | `value`, `after_fight` |
| `11_GREEN` | Goblin Tromba | 1 | 2 | LA SMETTIAMO DI FARE CASINO!? SONO LE DUE DI NOTTE DOMANI DEVO ANDARE A LAVORO. | - |
| `12_GREEN` | Pantera Smaterializzante | 3 | 4 | Trovarsene una contro è come avere un intero branco di assassine pronte ad azzannarti al collo. | - |
| `13_GREEN` | Il "DURO" dei Goblin | 4 | 5 | Quanti pettorali hai? 2!?!?!? Io 13!!! | - |
| `14_GREEN` | Goblin Astronauta | 6 | 8 | Più che un viaggio un'esperienza. O7 | - |
| `15_GREEN` | Lombrico Pugilista | 2 | 1 | Guadagni 1 Valore per ogni slot occupato in campo. | `value` |
| `16_GREEN` | Soldato Durian | 4 | 3 | Anche se le tue carte, ad eccezione di questa, perdono gli scontri, puoi decidere di lasciarle nello slot in cui le hai messe. | `after_fight` |
| `17_GREEN` | Cat of Cthulhu | 4 | 2 | Decidi le prossime carte da pescare, scegliendole direttamente dal mazzo. | `on_reveal` |
| `18_GREEN` | Fisk il Ladro | 4 | 4 | Scambia di posto due carte dell'avversario a tua scelta. | `on_reveal` |
| `19_GREEN` | Gleech .EXE | 3 | 4 | Alcuni rinunciano alla propria anima per rendersi immortali. Alcuni, la sacrificano per sfruttare il sistema. | - |
| `20_GREEN` | Gambetto di Re | 4 | 1 | **Supremazia.** Se giocata nello slot più alla tua sinistra, la tua carta nello slot più alla tua destra ottiene Supremazia. | `supremacy` |
| `21_GREEN` | Gerald Mago delle Mille Bombe | 4 | 6 | Nessuna donna, nessun dolore! E non ti preoccupare, sii felice. Perché ogni piccola cosa, andrà bene! | - |
| `22_GREEN` | Golem Esperto di Musica | 3 | 3 | Ha trovato un triangolo in una grotta. Sta provando a capire come suonarci degli accordi. | - |
| `23_GREEN` | Il Maestro | 7 | 5 | Se batti la carta avversaria, aggiungila sotto di te. Somma al proprio Valore quello di tutte le carte sotto di questa. | `value`, `after_fight` |
| `24_GREEN` | Grumsh di Zuundarya | 4 | 6 | **Vendetta.** Ottieni anche 1 Valore per ogni carta di Zuundarya dal tuo lato del campo. | `value`, `revenge` |
| `25_GREEN` | Nashara dei Mille Coltelli | 5 | 7 | Uno dei guerrieri più forti delle legioni del deserto. Si dice che anche solo guardarlo possa portare alla morte. | - |
| `26_GREEN` | Kaila la Maga Verde | 2 | 3 | Una maga verde conosciuta in tutta la foresta e oltre. Ha un ottimo rapporto con tutte le creature dei boschi. | - |
| `27_GREEN` | Kost Difensore della Foresta | 5 | 6 | **Supremazia.** Questa carta ha Supremazia quando affronta una carta "Terrore". | `supremacy` |
| `28_GREEN` | Golem Galattico | 8 | 11 | Delle pietre che hanno deciso di mettersi in comunità ed esplorare l'universo intero! | - |
| `29_GREEN` | Ysgarooth Drago Verde di Terrore | 12 | 18 | La fine naturale di un viaggio in antiche foreste. Chi abbatterà Ysgarooth? | - |
| `30_GREEN` | Mimic Astrale | 10 | 2 | Perdi per sempre un Token per aggiungere 5 Valore a questa carta. Il Token non è recuperabile. L'effetto è ripetibile. | `on_reveal` |
| `31_GREEN` | Piantina Verde | 1 | 2 | Attore principale in "Pinocchio". | - |
| `32_GREEN` | Scheletonto | 1 | 1 | MAMMA, pare che sono resuscitato! | - |
| `33_GREEN` | Star del Sottosuolo | 4 | 6 | Chi ha bisogno delle braccia, con delle gambe come queste? | - |
| `34_GREEN` | Terrore Coleottero | 5 | 8 | Le foreste vengono protette dai soldati di Bashoon, fra cui anche questi temibili coleotteri giganti. | - |
| `35_GREEN` | Totem Proibito di Bashoon | 11 | 6 | Rimuovi tutte le carte posizionate, ad eccezione di questa. Tutte le altre carte vengono scartate. | `on_reveal` |
| `36_GREEN` | Nobile Verde | 13 | 7 | **Effimera.** Per questa partita, i tuoi costi di evocazione sono dimezzati per difetto. | `on_reveal` |
| `37_GREEN` | Master K | 6 | 6 | Puoi decidere di scartare questa carta per scartarne una avversaria, non davanti a questa carta. | `on_reveal` |

## Bianche (4)

| Codice | Nome | Costo | Valore | Testo | Dove agisce |
|---|---|---|---|---|---|
| `01_WHITE` | Olam'Akhel | 4 | 99 | **Effimera.** Se batti la carta avversaria, hai vinto la partita. | `after_fight` |
| `02_WHITE` | Zerakiel | 10 | 28 | **Adiacente, Supremazia.** Le tue carte Adiacenti ottengono Supremazia. | `supremacy` |
| `03_WHITE` | Re Oltre la Soglia | 12 | 25 | Non devi spendere Token per evocare le carte. Anche se questa carta perde il combattimento, rimane in campo. Tutte le tue carte hanno +10 Valore. | `cost`, `value`, `after_fight` |
| `04_WHITE` | Don Sbrocco | 13 | 17 | Tutte le carte dal tuo lato del campo ottengono [Vendetta] finché Don Sbrocco e' in campo. | `revenge` |

## Viola (9)

| Codice | Nome | Costo | Valore | Testo | Dove agisce |
|---|---|---|---|---|---|
| `01_PURPLE` | Pinzimonio Edulcorato | 1 | 1 | **Vendetta.**  | - |
| `02_PURPLE` | Adgjar Drago Ametista di Terrore | 11 | 13 | Le tue carte [Adiacenti] non subiscono vantaggi di colore. | `shielded` |
| `03_PURPLE` | Lupa Effimera | 1 | 4 | **Effimera.** Se questa carta perde lo scontro, riprendi in mano una carta "Lupo" dai tuoi scarti. | `after_fight` |
| `04_PURPLE` | Ispettore Goblin di Qualità | 3 | 3 | Il Valore di base delle tue carte "Goblin" Adiacenti è almeno 6. | `value` |
| `05_PURPLE` | Cuoco di Atelassyan | 4 | 4 | Le altre tue carte "Atelassyan" hanno +3 Valore. | `value` |
| `06_PURPLE` | CronJob .EXE | 4 | 3 | Nei turni pari questa carta ha +4 Valore. | `value` |
| `07_PURPLE` | Bughunter .exe | 8 | 2 | Tutte le tue carte il cui Costo supera il Valore almeno un punto guadagnano [Supremazia] finché questa carta è in campo. | `supremacy` |
| `08_PURPLE` | Goblin Franchino | 5 | 1 | Questa carta ottiene [Supremazia] se presente almeno una altra carta dal tuo lato del campo con 3 Valore o meno, non Vuoto. | `replaces`, `supremacy` |
| `09_PURPLE` | Goblin Francone | 31 | 28 | Se scarti un "Goblin Franchino" sul tuo lato del campo, il Costo di questa carta è pari a 5. | `replaces` |

## Nere (5)

| Codice | Nome | Costo | Valore | Testo | Dove agisce |
|---|---|---|---|---|---|
| `01_BLACK` | Mietitore | 15 | 15 | Elimina tutte le carte in campo. Ogni turno, puoi eliminare una carta dal tuo lato del campo per fare avanzare di uno il segnalino. Perde 3 valore ogni turno. A 0, rimuovi Mietitore. | `on_reveal`, `every_turn`, `wear_out` |
| `02_BLACK` | Compagna di morte | 15 | 0 | L'avversario consuma tutti i suoi Token rimanenti meno uno. Questa carta ottiene valore pari a quel consumo. | `on_reveal` |
| `03_BLACK` | Zjerdonich | 30 | 44 | Questa carta perde 1 Valore per ogni carta sconfitta in campo. | `on_defeat` |
| `04_BLACK` | Snatcher | 7 | 0 | Annulla un qualsiasi combattimento prima che si svolga. Puoi eliminare la tua carta che doveva combattere. Ripete ogni turno. | `every_turn` |
| `05_BLACK` | Vakoou | 10 | 8 | Finché questa carta è in campo, annulla tutti gli effetti in campo, eccetto questa carta. | `silenced` |

## Carte Vuoto

Otto illustrazioni diverse, da `01_VOID` a `08_VOID`, con le stesse regole: costo 0, Valore 0, fanno da scudo.
