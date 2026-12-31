"""Crea docs/wiki/Catalogo.md: tutte le carte, con i momenti in cui core/effects.gd le usa.
Da rifare quando cambiano carte o effetti:  python tools/make_wiki_cards.py"""
import json, re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
cards = json.loads((ROOT / 'data/cards.json').read_text(encoding='utf-8'))
code = (ROOT / 'core/effects.gd').read_text(encoding='utf-8')

# Per ogni funzione, quali codici di carta nomina.
uses, consts = {}, dict(re.findall(r'^const (\w+) := "(\d\d_[A-Z]+)"', code, re.M))
for part in re.split(r'^static func ', code, flags=re.M)[1:]:
    name = re.match(r'\w+', part).group()
    for cid in re.findall(r'"(\d\d_(?:BLUE|RED|GREEN|WHITE|PURPLE|BLACK))"', part):
        uses.setdefault(cid, []).append(name)
# Vaelor sta in una costante, usata da Duel.silenced.
for cid in consts.values():
    uses.setdefault(cid, []).append('silenced')

NAMES = [('BLUE', 'Blu'), ('RED', 'Rosse'), ('GREEN', 'Verdi'), ('WHITE', 'Bianche'), ('PURPLE', 'Viola'), ('BLACK', 'Nere')]
out = ['# Catalogo delle carte', '',
    'Pagina creata da [tools/make_wiki_cards.py](../../tools/make_wiki_cards.py): non modificarla a mano.', '',
    'L\'ultima colonna dice in quali funzioni di [core/effects.gd](../../core/effects.gd) compare la carta (vedi [Gli effetti](Effetti.md)). '
    'Un trattino vuol dire che nessuna funzione la nomina: è una carta senza effetto, oppure le basta una parola chiave.', '']
for colour, title in NAMES:
    some = [(k, c) for k, c in cards.items() if c['colore'] == colour]
    if not some:
        continue
    out += [f'## {title} ({len(some)})', '', '| Codice | Nome | Costo | Valore | Testo | Dove agisce |', '|---|---|---|---|---|---|']
    for k, c in sorted(some):
        text = ' '.join(c['effetto'].split()).replace('|', '\\|').replace('<', '&lt;')
        keys = f"**{', '.join(c['keywords'])}.** " if c['keywords'] else ''
        where = ', '.join(f'`{f}`' for f in dict.fromkeys(uses.get(k, []))) or '-'
        out.append(f"| `{k}` | {c['nome']} | {c['costo']} | {c['valore']} | {keys}{text} | {where} |")
    out.append('')
out += ['## Carte Vuoto', '', 'Otto illustrazioni diverse, da `01_VOID` a `08_VOID`, con le stesse regole: costo 0, Valore 0, fanno da scudo.', '']
(ROOT / 'docs/wiki/Catalogo.md').write_text('\n'.join(out), encoding='utf-8', newline='\n')
print('Carte:', sum(c['colore'] != 'VOID' for c in cards.values()), '- con una funzione:', len(uses))
