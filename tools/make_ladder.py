"""Rifa' data/ladder.json: mazzi di partenza, mazzi dei bot e carte che si possono bannare nella Scalata.
  python tools/make_ladder.py"""
import json, pathlib
R = pathlib.Path(__file__).parent.parent / 'data'
load = lambda n: json.loads((R / n).read_text(encoding='utf-8'))
cards, decks, story = load('cards.json'), load('decks.json'), load('story.json')
by_name = {c['nome']: k for k, c in cards.items()}
# I mazzi di base di un solo colore perdevano 99 volte su 100 contro il colore che li batte. Qui restano 15 carte del
# mazzo di base e 10 Comuni degli altri due colori, scelte col simulatore perche' i tre mazzi siano alla pari.
START = {
    'BLUE': ('Zanne della Tempesta', '01_BLUE*2 02_BLUE 04_BLUE 07_BLUE*2 08_BLUE*2 11_BLUE 12_BLUE*2 15_BLUE 16_BLUE 17_BLUE 21_BLUE 12_GREEN 14_GREEN 15_GREEN 25_GREEN 01_RED 07_RED 12_RED*2 13_RED*2'),
    'RED': ('Cuore del Vuoto', '01_RED 03_RED 04_RED 06_RED 08_RED 12_RED*2 14_RED 15_RED 19_RED 20_RED 22_RED 23_RED 24_RED 27_RED 01_BLUE 11_BLUE 12_BLUE 13_BLUE*2 07_GREEN 12_GREEN 19_GREEN 22_GREEN 34_GREEN'),
    'GREEN': ('Bosco Infinito', '05_GREEN 09_GREEN 12_GREEN 14_GREEN 15_GREEN 16_GREEN 18_GREEN 21_GREEN*2 24_GREEN 25_GREEN*2 27_GREEN 28_GREEN 33_GREEN 01_BLUE 08_BLUE 14_BLUE*2 29_BLUE 31_BLUE 08_RED 22_RED 23_RED 27_RED'),
}

# Le piu' forti secondo le simulazioni del 31 dicembre 2026, piu' le Bianche: bannare carte deboli non servirebbe.
BAN = ['Formicidae', 'Bughunter .exe', 'Chimera del Sogno', 'Vakoou', 'Una Letterale Papera', 'Contabile Fantasma', 'Meelena di Zuundarya',
       'Judas dal pianeta Terra', 'Canguro del Sogno', 'Skerwalash Terrore Sottomarino', 'Ad Block .exe', "Guntrox Golem dell'Avarizia",
       'Feroce Lupo da Battaglia', 'Serpente del Sogno', 'Commodoro Pomodoro', 'Grumsh di Zuundarya', 'Master K', 'Il Macellaio', 'Vaelor di Zuundarya', 'Mietitore']

def starter(colour, name, cards_):
    """25 carte, piu' 5 Comuni che il mazzo non ha: tre del suo colore e una di ciascuno degli altri."""
    deck = [k for x in cards_.split() for k in [x.split('*')[0]] * int((x + '*1').split('*')[1])]
    def common(c, many):
        more = [k for _, k in sorted((v['costo'], k) for k, v in cards.items() if v['colore'] == c and v['rarita'].startswith('Comune') and k not in deck and v['costo'] <= 6)]
        return more[::max(1, len(more) // many)][:many]
    extra = [k for c in ('BLUE', 'RED', 'GREEN') for k in common(c, 3 if c == colour else 1)]
    assert len(deck) == 25 and len(extra) == 5 and sum(cards[k]['colore'] == colour for k in deck) == 15
    return {'name': name, 'deck': deck, 'extra': extra}

# Un gruppo per divisione, da Bronzo a Maestro: nomi di mazzi di base, numeri di sfide e di ombre della Storia.
# "Goblin in Festa" sta ad Argento: batteva i mazzi di partenza quasi sempre.
TIERS = [(['Piccola Peste'], range(0, 4), []),
         (['Goblin in Festa', 'Rabbia di Pinzimonio', 'Marea di Atelassyan', 'Sogno e Vuoto', 'Cimitero Inquieto'], range(4, 9), []),
         (['Branco del Nord', 'Eroi di Zuundarya', 'Trucchi e Inganni', 'Terrore dei Draghi'], range(9, 15), []),
         ([], range(15, 21), range(0, 4)),
         ([], [18, 20], range(4, 10))]
low = {n.lower(): k for n, k in by_name.items()}
starters = {c: starter(c, n, k) for c, (n, k) in START.items()}
out = {'starters': starters,
       'bots': [[decks[n] for n in a] + [story['stages'][i]['deck'] for i in b] + [story['dark']['stages'][i]['deck'] for i in c] for a, b, c in TIERS],
       'bannable': sorted([low[n.lower()] for n in BAN] + [k for k, c in cards.items() if c['colore'] == 'WHITE'])}
out['bots'][0] = [s['deck'] for s in starters.values()] + out['bots'][0]
(R / 'ladder.json').write_text(json.dumps(out, ensure_ascii=False, separators=(',', ':')) + '\n', encoding='utf-8')
for c, s in out['starters'].items(): print(c, [cards[k]['nome'] for k in s['extra']])
print([len(x) for x in out['bots']], len(out['bannable']))
