"""Rifa' data/ladder.json: mazzi di partenza, mazzi dei bot e carte che si possono bannare nella Scalata.
  python tools/make_ladder.py"""
import json, pathlib
R = pathlib.Path(__file__).parent.parent / 'data'
load = lambda n: json.loads((R / n).read_text(encoding='utf-8'))
cards, decks, story = load('cards.json'), load('decks.json'), load('story.json')
by_name = {c['nome']: k for k, c in cards.items()}
START = {'BLUE': 'Zanne della Tempesta (BLU)', 'RED': 'Cuore del Vuoto (ROSSO)', 'GREEN': 'Bosco Infinito (VERDE)'}

# Le piu' forti secondo le simulazioni del 31 dicembre 2026, piu' le Bianche: bannare carte deboli non servirebbe.
BAN = ['Formicidae', 'Bughunter .exe', 'Chimera del Sogno', 'Vakoou', 'Una Letterale Papera', 'Contabile Fantasma', 'Meelena di Zuundarya',
       'Judas dal pianeta Terra', 'Canguro del Sogno', 'Skerwalash Terrore Sottomarino', 'Ad Block .exe', "Guntrox Golem dell'Avarizia",
       'Feroce Lupo da Battaglia', 'Serpente del Sogno', 'Commodoro Pomodoro', 'Grumsh di Zuundarya', 'Master K', 'Il Macellaio', 'Vaelor di Zuundarya', 'Mietitore']

def starter(colour, name):
    """25 carte del mazzo piu' 5 Comuni dello stesso colore che non ha."""
    deck = decks[name]
    more = sorted((c['costo'], k) for k, c in cards.items() if c['colore'] == colour and c['rarita'].startswith('Comune') and k not in deck and c['costo'] <= 6)
    step = max(1, len(more) // 5)
    extra = [k for _, k in more[::step]][:5]
    extra += [k for _, k in more if k not in extra][:5 - len(extra)]
    extra += [k for k in sorted(set(deck)) if deck.count(k) < 3 and cards[k]['nome'] not in BAN][:5 - len(extra)]
    assert len(deck) == 25 and len(extra) == 5
    return {'name': name.split(' (')[0], 'deck': deck, 'extra': extra}

# Un gruppo per divisione, da Bronzo a Maestro: nomi di mazzi di base, numeri di sfide e di ombre della Storia.
TIERS = [(list(START.values()) + ['Piccola Peste', 'Goblin in Festa'], range(0, 4), []),
         (['Rabbia di Pinzimonio', 'Marea di Atelassyan', 'Sogno e Vuoto', 'Cimitero Inquieto'], range(4, 9), []),
         (['Branco del Nord', 'Eroi di Zuundarya', 'Trucchi e Inganni', 'Terrore dei Draghi'], range(9, 15), []),
         ([], range(15, 21), range(0, 4)),
         ([], [18, 20], range(4, 10))]
low = {n.lower(): k for n, k in by_name.items()}
out = {'starters': {c: starter(c, n) for c, n in START.items()},
       'bots': [[decks[n] for n in a] + [story['stages'][i]['deck'] for i in b] + [story['dark']['stages'][i]['deck'] for i in c] for a, b, c in TIERS],
       'bannable': sorted([low[n.lower()] for n in BAN] + [k for k, c in cards.items() if c['colore'] == 'WHITE'])}
(R / 'ladder.json').write_text(json.dumps(out, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
for c, s in out['starters'].items(): print(c, [cards[k]['nome'] for k in s['extra']])
print([len(x) for x in out['bots']], len(out['bannable']))
