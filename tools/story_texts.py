"""Testi della Storia in un file semplice da modificare, e ritorno in data/story.json.
Uso:  python tools/story_texts.py esporta    crea expansions/testi-storia.txt (non sovrascrive)
      python tools/story_texts.py importa    riporta i testi in data/story.json
La sezione SCHERMATE sta nel codice (ui/story.gd) e va riportata a mano."""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA, TXT = ROOT / "data/story.json", ROOT / "expansions/testi-storia.txt"
FIELDS = {"NOME": "name", "LUOGO": "place", "PRIMA": "before", "DOPO": "after"}

HELP = """TESTI DELLA STORIA

Come si usa:
- Scrivi quello che vuoi sotto le etichette. Virgolette, accenti e "a capo" vanno bene.
- Non cambiare le righe che cominciano con === e le etichette in maiuscolo con i due punti (NOME: LUOGO: PRIMA: DOPO:).
- PRIMA si legge prima del duello, DOPO quando hai vinto.
- Per stare bene anche sul telefono: PRIMA fino a circa 230 caratteri, DOPO fino a circa 200.
- Nelle intro e nei finali ogni PAGINA e' una schermata. Puoi aggiungerne o toglierne.
"""
SCREENS = """=== SCHERMATE
(Le parole tra parentesi quadre le mette il gioco: puoi spostarle, ma lasciale scritte cosi'.)

TITOLO DELL'INTRO:
La caccia comincia

TITOLO DEL FINALE:
Il tesoro

TITOLO QUANDO PERDI:
La caccia finisce qui

TESTO QUANDO PERDI:
[avversario] ti ha fermato alla sfida [numero] di 21.

Le carte tornano nella busta, ma la mappa la ricordi ancora.
Il tuo record: [record].

TITOLO QUANDO HAI VINTO TUTTO:
Storia completata

TESTO QUANDO HAI VINTO TUTTO:
Hai vinto tutti i 21 duelli.
Ci sei riuscito alla caccia n. [numero].

Nella prossima caccia, guarda bene cosa resta sul tavolo dopo le bustine.

LA CARTA NERA SUL TAVOLO:
Le bustine sono finite.
Sul tavolo, però, è rimasta una carta.

PULSANTE PER LASCIARE LA CARTA NERA:
Lasciala dov'è

TITOLO DELL'INTRO SEGRETA:
La Storia Segreta

TITOLO DEL DONO SEGRETO:
Un dono dal buio

TITOLO DEL FINALE SEGRETO:
Sotto il trono

TITOLO QUANDO PERDI NELLA SEGRETA:
Il buio ti rimanda su

TESTO QUANDO PERDI NELLA SEGRETA:
[avversario] ti ha fermato all'ombra [numero] di 10.

Ti risvegli nel bosco, con le tasche vuote.
Per ritrovare la carta nera dovrai vincere di nuovo la Storia.
Il tuo record: [record].

TITOLO QUANDO HAI VINTO LA SEGRETA:
Storia Segreta completata

TESTO QUANDO HAI VINTO LA SEGRETA:
Hai vinto tutti i 10 duelli nel buio.
Ci sei riuscito alla discesa n. [numero].
"""


def pages(title, texts):
    return f"=== {title}\n\n" + "\n\n".join(f"PAGINA {i}:\n{t}" for i, t in enumerate(texts, 1))


def stages(word, boss, items):
    return [f"=== {word} {i}" + (f" ({boss})" if s["boss"] else "") + "\n\n"
            + "\n\n".join(f"{k}:\n{s[v]}" for k, v in FIELDS.items() if s[v] or k != "DOPO") for i, s in enumerate(items, 1)]


def write(d):
    k = d["dark"]
    parts = [HELP.strip(), pages("INTRO", d["intro"]), *stages("SFIDA", "boss", d["stages"]), pages("FINALE", d["ending"]),
             pages("INTRO SEGRETA", k["intro"]), "=== DONO SEGRETO\n\nPAGINA 1:\n" + k["gift"], *stages("OMBRA", "boss", k["stages"]),
             pages("FINALE SEGRETO", k["ending"]), SCREENS.strip()]
    return "\n\n\n".join(parts) + "\n"


def read(text, d):
    """Mette nei dati i testi del file. Si ferma se manca qualcosa."""
    text = text.lstrip("\ufeff").replace("\r\n", "\n")
    got = {}
    for block in re.split(r"^===\s*", text, flags=re.M)[1:]:
        head, _, body = block.partition("\n")
        bits = re.split(r"^((?:PAGINA \d+|NOME|LUOGO|PRIMA|DOPO)):[ \t]*", body, flags=re.M)
        got[re.sub(r"\s*\(.*", "", head).strip()] = [(bits[i], bits[i + 1].strip()) for i in range(1, len(bits), 2)]
    lines = lambda t: [x for _, x in got[t] if x]
    k = d["dark"]
    d["intro"], d["ending"], k["intro"], k["ending"] = lines("INTRO"), lines("FINALE"), lines("INTRO SEGRETA"), lines("FINALE SEGRETO")
    k["gift"] = "\n".join(lines("DONO SEGRETO"))
    for word, items in (("SFIDA", d["stages"]), ("OMBRA", k["stages"])):
        for i, s in enumerate(items, 1):
            new = dict(got[f"{word} {i}"])
            for label, key in FIELDS.items():
                s[key] = new.get(label, "")
                assert s[key] or (label == "DOPO" and i == len(items)), f"{word} {i}: manca {label}"
    assert d["intro"] and d["ending"] and k["intro"] and k["ending"] and k["gift"], "manca una pagina"
    return d


def dump(d):
    """Come story.json: gli elenchi di carte stanno su una riga sola."""
    one = lambda m: "[" + ", ".join(x.strip() for x in m[1].split(",")) + "]"
    return re.sub(r'\[((?:\s*"\d\d_[A-Z]+",?)+)\s*\]', one, json.dumps(d, ensure_ascii=False, indent=1)) + "\n"


if __name__ == "__main__":
    raw = DATA.read_text(encoding="utf-8")
    data = json.loads(raw)
    if sys.argv[1:] == ["esporta"]:
        assert not TXT.exists(), f"{TXT} esiste gia'"
        TXT.write_text(write(data), encoding="utf-8-sig", newline="\r\n")   # si apre bene anche col Blocco note
        assert read(TXT.read_text(encoding="utf-8"), json.loads(raw)) == data, "il giro di andata e ritorno perde qualcosa"
        print("Creato", TXT)
    elif sys.argv[1:] == ["importa"]:
        new = read(TXT.read_text(encoding="utf-8"), json.loads(raw))
        old = [s for x in (data["stages"], data["dark"]["stages"]) for s in x]
        for a, b in zip(old, new["stages"] + new["dark"]["stages"]):
            for key in FIELDS.values():
                if a[key] != b[key]:
                    print(f"{a['name']}: {key}")
        DATA.write_text(dump(new), encoding="utf-8", newline="\n")
    else:
        print(__doc__)
