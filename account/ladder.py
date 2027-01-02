"""La Scalata (classificata): rank, Token, raccolta di carte, bustine, negozio, materiali, bot e classifica.
Tutti i conti si fanno qui: il gioco mostra e chiede, ma non decide mai quanti Token o quali carte hai.
account/server.py aggiunge queste richieste alle sue. Accanto servono cards.json e ladder.json, copie di quelli in data/."""
import json, pathlib, random, time
from collections import Counter
import words

HERE = pathlib.Path(__file__).parent
def load(name):
    for p in (HERE / name, HERE.parent / 'data' / name):
        if p.exists(): return json.loads(p.read_text(encoding='utf-8'))
    raise FileNotFoundError(name)

ALL = load('cards.json')
DATA = load('ladder.json')
CARDS = {k: c for k, c in ALL.items() if c['colore'] != 'VOID'}
RARITIES = ['Comune', 'Non Comune', 'Rara', 'Segreta']
def rarity(k): return 'Comune' if CARDS[k]['rarita'].startswith('Comune') else CARDS[k]['rarita']
BY_RARITY = {r: [k for k in CARDS if rarity(k) == r] for r in RARITIES}

DIVISIONS = ['Bronzo', 'Argento', 'Oro', 'Platino', 'Maestro']
STEP = 100                       # punti di ogni sotto rank
BASE, MOST = 10, 30              # Token che non si spendono mai, e massimo giocabile
MIN_DECK, MAX_DECK, MAX_DECKS = 25, 60, 12
POOL = 30                        # carte di partenza

def division(points): return min(4, points // (STEP * 3))

# Valori modificabili dal pannello amministratore: nome, minimo, massimo, normale
NUMBERS = {'win_points': (1, 100, 25), 'lose_points': (0, 100, 10), 'lose_more': (0, 20, 3), 'win_tokens': (0, 50, 4), 'lose_tokens': (0, 50, 2),
    'bots': (0, 1, 1),               # 0: nella Scalata si aspettano solo persone
    'bot_decks': (0, 10, 5),         # quante volte su 10 un bot prende il mazzo di un giocatore del rank
    'pack': (1, 100, 6), 'shop_many': (1, 12, 6),
    'turn_min': (1, 30, 5), 'free_min': (1, 30, 5), 'ban_secs': (10, 300, 30), 'edit_secs': (20, 600, 120)}   # tempi dei duelli (free_min: stanze online libere): li applica net/server.gd
for r, odds, price, shard, craft in zip(RARITIES, (600, 300, 85, 15), (2, 4, 10, 25), (5, 10, 30, 100), (25, 50, 150, 500)):
    NUMBERS |= {'odds ' + r: (0, 1000, odds), 'price ' + r: (1, 200, price), 'shard ' + r: (0, 2000, shard), 'craft ' + r: (1, 5000, craft)}
# Cio' che l'amministratore puo' cambiare a un giocatore: minimo e massimo
PLAYER = {'points': (0, 100000), 'best': (0, 100000), 'tokens': (BASE, 9999), 'shards': (0, 999999), 'won': (0, 99999), 'lost': (0, 99999), 'drawn': (0, 99999),
    'gained': (0, 99999), 'earned': (0, 999999), 'packs': (0, 99999), 'crushed': (0, 99999), 'quick': (0, 99999)}
# Contati da sempre, e non scendono mai: carte ottenute, Token guadagnati, bustine aperte, carte sbriciolate, vittorie lampo
COUNTS = ('gained', 'earned', 'packs', 'crushed', 'quick')
# I premi della Bacheca: cosa si conta e quanto ne serve. Nomi e disegni stanno in ui/awards.gd.
PRIZE = {'cards100': ('gained', 100), 'cards200': ('gained', 200), 'cards300': ('gained', 300),
    'packs5': ('packs', 5), 'packs10': ('packs', 10), 'packs25': ('packs', 25), 'packs60': ('packs', 60), 'packs100': ('packs', 100),
    'gems30': ('earned', 30), 'gems100': ('earned', 100), 'gems1000': ('earned', 1000),
    'crush5': ('crushed', 5), 'crush10': ('crushed', 10), 'crush25': ('crushed', 25), 'crush100': ('crushed', 100), 'wins10': ('won', 10), 'quick1': ('quick', 1)}
LAST = 'winner'                  # chi ha tutto il resto della Bacheca: premi, medaglie e uno stemma per ogni divisione
SETS = {'set2': 2, 'set3': 3, 'set4': 4}   # almeno una copia di ogni carta non bannata, fino a questa rarita'
NEAR_DECK = 3                    # due mazzi che differiscono al massimo di tante carte sono la stessa ricetta
SAVES = 20                       # modifiche annullabili per ogni giocatore
NO_STORY = {'version': 1, 'phase': 'intro', 'campaign': 'forte', 'parked': {}, 'owned': {}, 'found': [], 'deck': [], 'packs': [], 'fresh': [], 'opened': 0, 'step': 0, 'duel': {}, 'tries': 0, 'best': 0, 'dark_key': False}   # una Storia mai cominciata, valida per core/story.gd
# Per ogni carta: si trova nelle bustine, puo' stare nel negozio, si puo' bannare prima di un duello, copie permesse (0 = bannata)
BANNED = {'01_WHITE'}            # bannate se l'amministratore non dice altro: Olam'Akhel
def most_copies(k): return 1 if CARDS[k]['colore'] in ('WHITE', 'BLACK') else 3
def normal_card(k): return {'pack': True, 'shop': True, 'ban': k in DATA['bannable'], 'limit': 0 if k in BANNED else most_copies(k)}

SCHEMA = """
create table if not exists ladder(user integer primary key references users on delete cascade, points integer not null default 0,
  best integer not null default 0, tokens integer not null, shards integer not null default 0, pool text not null, decks text not null,
  chosen text not null, won integer not null default 0, lost integer not null default 0, drawn integer not null default 0, started integer not null);
create table if not exists ladder_log(id integer primary key, user integer not null references users on delete cascade, game text not null,
  at integer not null, foe text not null, foe_points integer not null, bot integer not null, result integer not null,
  points integer not null, tokens integer not null, unique(user, game));
create table if not exists ladder_notes(user integer not null references users on delete cascade, deck text not null, data text not null,
  seen integer not null default 0, primary key(user, deck));
create table if not exists ladder_saves(id integer primary key autoincrement, user integer not null references users on delete cascade, at integer not null, data text not null);
create table if not exists ladder_rules(id integer primary key autoincrement, at integer not null, data text not null);
create table if not exists ladder_decks(id integer primary key, user integer references users on delete cascade, rank integer not null, deck text not null,
  won integer not null default 0, lost integer not null default 0, drawn integer not null default 0, human integer not null default 0, human_won integer not null default 0, at integer not null);
create index if not exists l2 on ladder_decks(rank, deck);
create index if not exists l0 on ladder(points); create index if not exists l1 on ladder_log(user, id);
"""

NAMES = ['Ale', 'Vale', 'Fra', 'Lory', 'Nico', 'Teo', 'Gio', 'Sam', 'Ricky', 'Dani', 'Kira', 'Zeno', 'Marty', 'Luca', 'Elia', 'Giada', 'Tommy', 'Viola', 'Leo', 'Mirko', 'Sofi', 'Pippo', 'Gaia', 'Dario']
NICKS = ['Lupo', 'Drago', 'Gufo', 'Volpe', 'Corsaro', 'Goblin', 'Squalo', 'Orso', 'Ragno', 'Falco', 'Cinghiale', 'Mago', 'Tasso', 'Kraken', 'Polpo', 'Riccio', 'Ombra', 'Papera']
TAILS = ['99', '07', '_ITA', 'Pro', '88', '_x', '2000', 'TV', 'GG', '', '', '23', '_91', '01', 'zz', '42']


class Ladder:
    """Si unisce ad App di account/server.py, che mette a disposizione db, user e admin."""
    Bad = ValueError             # la sostituisce account/server.py con la sua
    dice = random.SystemRandom()
    STORY = ('story', 'dark')    # i premi di AWARDS in account/server.py: gli altri dipendono dai numeri del giocatore
    PRIZES = STORY + (LAST,)     # quelli che l'amministratore da' e toglie a mano

    # ---- regole di adesso
    def ladder_rules(self, c):
        """Solo le differenze dai valori normali."""
        r = c.execute('select data from ladder_rules order by id desc limit 1').fetchone()
        return json.loads(r['data']) if r else {'numbers': {}, 'cards': {}}

    def ladder_now(self, c):
        t = self.ladder_rules(c)
        return {k: t['numbers'].get(k, n[2]) for k, n in NUMBERS.items()}, {k: normal_card(k) | t['cards'].get(k, {}) for k in CARDS}

    def ladder_clean(self, t):
        if not isinstance(t, dict): raise self.Bad('Valori non validi.')
        out = {'numbers': {}, 'cards': {}}
        for part in ('numbers', 'cards'):
            if not isinstance(t.get(part, {}), dict): raise self.Bad('Valori non validi.')
        for k, v in t.get('numbers', {}).items():
            if k not in NUMBERS or isinstance(v, bool) or not isinstance(v, (int, float)) or v != v or not NUMBERS[k][0] <= v <= NUMBERS[k][1]: raise self.Bad('Valori non validi.')
            if int(v) != NUMBERS[k][2]: out['numbers'][k] = int(v)
        for k, v in t.get('cards', {}).items():
            if k not in CARDS: continue   # una carta tolta dal gioco
            if not isinstance(v, dict): raise self.Bad('Valori non validi.')
            usual, diff = normal_card(k), {}
            for what, x in v.items():
                if what not in usual: raise self.Bad('Valori non validi.')
                if what == 'limit':
                    if isinstance(x, bool) or not isinstance(x, (int, float)) or not 0 <= x <= 3: raise self.Bad('Valori non validi.')
                    x = int(x)
                elif not isinstance(x, bool): raise self.Bad('Valori non validi.')
                if x != usual[what]: diff[what] = x
            if diff: out['cards'][k] = diff
        return out

    def ladder_admin_view(self, c):
        return {'rules': self.ladder_rules(c), 'numbers': {k: list(v) for k, v in NUMBERS.items()}, 'cards': {k: normal_card(k) for k in CARDS},
            'players': c.execute('select count(*) n from ladder').fetchone()['n']}

    def api_admin_ladder(self, c, d, ip): self.admin(d); return self.ladder_admin_view(c)

    def api_admin_ladder_save(self, c, d, ip):
        self.admin(d); raw = json.dumps(self.ladder_clean(d.get('rules')))
        c.execute('insert into ladder_rules(at,data) values(?,?)', (int(time.time()), raw)); return self.ladder_admin_view(c)

    def api_admin_ladder_undo(self, c, d, ip):
        self.admin(d)
        if not c.execute('delete from ladder_rules where id=(select max(id) from ladder_rules)').rowcount: raise self.Bad('Non c\'è niente da annullare: valgono già i valori originali.')
        return self.ladder_admin_view(c)

    # ---- ricette: come va ogni mazzo in ogni rank
    def ladder_played(self, c, uid, rank, deck, res, human):
        """Un duello finito con questo mazzo. "uid" e' None se lo giocava un bot. Si conta il mazzo scelto, prima dei ban di quel duello."""
        if not isinstance(deck, list) or not deck or len(deck) > MAX_DECK or not all(isinstance(k, str) and k in CARDS for k in deck): return
        raw = json.dumps(sorted(deck)); now = int(time.time())
        r = c.execute('select id from ladder_decks where rank=? and deck=? and user is ?', (rank, raw, uid)).fetchone()
        i = r['id'] if r else c.execute('insert into ladder_decks(user,rank,deck,at) values(?,?,?,?)', (uid, rank, raw, now)).lastrowid
        c.execute(f"update ladder_decks set {({1: 'won', 0: 'drawn', -1: 'lost'})[res]}={({1: 'won', 0: 'drawn', -1: 'lost'})[res]}+1, human=human+?, human_won=human_won+?, at=? where id=?", (int(human), int(human and res == 1), now, i))

    def ladder_recipes(self, c, rank, bots, most=20):
        """I mazzi migliori di un rank. Quelli che differiscono di poche carte sono la stessa ricetta: si mostra il piu' giocato.
        L'ordine e' il minimo di vittorie di cui ci si puo' fidare (Wilson), cosi' 1 su 1 non batte 9 su 10."""
        total = lambda x: x['won'] + x['lost'] + x['drawn']; groups = []
        rows = c.execute(f"select d.*, u.username from ladder_decks d left join users u on u.id=d.user where d.rank=? and d.user is {'' if bots else 'not '}null order by won+lost+drawn desc, d.id limit 1000", (rank,)).fetchall()
        for x in rows:
            deck = json.loads(x['deck']); many = Counter(deck)
            g = next((g for g in groups if max(len(deck), len(g['deck'])) - sum((many & g['many']).values()) <= NEAR_DECK), None)
            if not g: g = {'deck': deck, 'many': many, 'names': [], 'seen': set(), **dict.fromkeys(('won', 'lost', 'drawn', 'human', 'human_won'), 0)}; groups.append(g)
            g['seen'].add(x['deck'])
            for k in ('won', 'lost', 'drawn', 'human', 'human_won'): g[k] += x[k]
            if x['username'] and x['username'] not in g['names']: g['names'].append(x['username'])
        def sure(g): n = total(g); p = (g['won'] + g['drawn'] / 2) / n; return (p + 0.5 / n - (p * (1 - p) / n + 0.25 / n / n) ** 0.5) / (1 + 1 / n)
        groups.sort(key=lambda g: (-sure(g), -total(g)))
        return [{k: v for k, v in g.items() if k not in ('many', 'seen')} | {'names': g['names'][:4], 'variants': len(g['seen'])} for g in groups[:most]]

    def api_admin_ladder_recipes(self, c, d, ip):
        self.admin(d); return {'ranks': [{'players': self.ladder_recipes(c, i, False), 'bots': self.ladder_recipes(c, i, True)} for i in range(len(DIVISIONS))]}

    # ---- premi della Scalata
    def ladder_setup(self, c):
        """Le colonne aggiunte dopo. Carte e Token gia' ottenuti si ricavano, bustine e carte sbriciolate partono da zero."""
        have = {r['name'] for r in c.execute('pragma table_info(ladder)')}
        for k in COUNTS:
            if k not in have: c.execute(f'alter table ladder add column {k} integer not null default 0')
        if 'gained' in have: return
        for r in c.execute('select user, tokens, pool from ladder').fetchall():
            log = c.execute('select coalesce(sum(tokens),0) n from ladder_log where user=? and tokens>0', (r['user'],)).fetchone()['n']
            c.execute('update ladder set gained=?, earned=? where user=?', (sum(json.loads(r['pool']).values()), max(r['tokens'], BASE + log), r['user']))
            self.ladder_prizes(c, self.climber(c, r['user']))

    def prize_goals(self, c):
        """Quanto serve per ogni premio: l'amministratore puo' cambiarlo (pannello, linguetta Premi)."""
        t = self.tuning(c)['tuning'].get('prizes', {}); out = {}
        for k, (what, many) in PRIZE.items():
            v = t[k].get('goal') if k in t else None
            out[k] = what, int(v) if isinstance(v, (int, float)) and not isinstance(v, bool) and 1 <= v <= 100000 else many
        return out

    def ladder_goals(self, c, r, cards):
        """{premio: [a che punto e', quanto serve]}"""
        out = {k: [min(r[what], many), many] for k, (what, many) in self.prize_goals(c).items()}
        out['quick1'] = [min(r['quick'], 1), 1]   # qui il numero dice entro che turno, non quante volte
        for k, top in SETS.items():
            need = [x for x in CARDS if cards[x]['limit'] > 0 and RARITIES.index(rarity(x)) < top]
            out[k] = [sum(x in r['pool'] for x in need), len(need)]
        return out

    def ladder_met(self, c, r, cards): return [k for k, (now, goal) in self.ladder_goals(c, r, cards).items() if now >= goal]

    def ladder_prizes(self, c, r, cards=None): self.give(c, r['user'], self.ladder_met(c, r, cards or self.ladder_now(c)[1]))

    def crown(self, have, best):
        """Per il premio LAST: [quanti ne ha, quanti sono]. "best" e' il record di punti, None se non gioca la Scalata."""
        rest = (*self.STORY, *PRIZE, *SETS)
        return [sum(k in have for k in rest) + (0 if best is None else division(best) + 1), len(rest) + len(DIVISIONS)]

    def ladder_best(self, c, uid):
        r = c.execute('select best from ladder where user=?', (uid,)).fetchone(); return r['best'] if r else None

    def ladder_points(self, c, uid):
        r = c.execute('select points from ladder where user=?', (uid,)).fetchone(); return r['points'] if r else None

    def ladder_progress(self, c, uid, have):
        out = {LAST: self.crown(have, self.ladder_best(c, uid))}
        return out | (self.ladder_goals(c, self.climber(c, uid), self.ladder_now(c)[1]) if self.ladder_points(c, uid) is not None else {})

    # ---- un giocatore, dal pannello amministratore
    def climber_view(self, c, uid):
        u = c.execute('select username, awards from users where id=?', (uid,)).fetchone()
        if not u: raise self.Bad('Giocatore non trovato.')
        last = c.execute('select at from ladder_saves where user=? order by id desc limit 1', (uid,)).fetchone()
        out = {'user': uid, 'username': u['username'], 'awards': json.loads(u['awards']), 'undo': last['at'] if last else 0, 'limits': {k: list(v) for k, v in PLAYER.items()}}
        if not c.execute('select 1 from ladder where user=?', (uid,)).fetchone(): return out | {'started': False}
        r = self.climber(c, uid); return out | {'started': True} | {k: r[k] for k in (*PLAYER, 'pool', 'decks', 'chosen')}

    def climber_id(self, d):
        self.admin(d); uid = d.get('user')
        if isinstance(uid, bool) or not isinstance(uid, (int, float)) or uid != int(uid): raise self.Bad('Richiesta non valida.')
        return int(uid)

    def api_admin_climber(self, c, d, ip): return self.climber_view(c, self.climber_id(d))

    def api_admin_climber_start(self, c, d, ip):
        uid = self.climber_id(d); self.climber_view(c, uid); self.api_ladder_start(c, d, {'id': uid}); return self.climber_view(c, uid)

    def api_admin_climber_save(self, c, d, ip):
        """Solo cio' che cambia: "set" i numeri, "pool" le copie di ogni carta (0 = tolta), "awards" {premio: si' o no}."""
        uid = self.climber_id(d); r = self.climber(c, uid, True); new, pool, prizes = (d.get(k, {}) for k in ('set', 'pool', 'awards'))
        whole = lambda v, a, b: not isinstance(v, bool) and isinstance(v, (int, float)) and a <= v <= b and v == int(v)
        if not all(isinstance(x, dict) for x in (new, pool, prizes)): raise self.Bad('Valori non validi.')
        for k, v in new.items():
            if k not in PLAYER or not whole(v, *PLAYER[k]): raise self.Bad('Valori non validi.')
        if not all(k in CARDS and whole(v, 0, 99) for k, v in pool.items()) or not all(k in self.PRIZES and isinstance(v, bool) for k, v in prizes.items()): raise self.Bad('Valori non validi.')
        had = json.loads(c.execute('select awards from users where id=?', (uid,)).fetchone()['awards'])
        self.climber_keep(c, uid, r | {'awards': had})
        _, cards = self.ladder_now(c); before = self.ladder_met(c, r, cards); full = lambda have: (lambda n: n[0] == n[1])(self.crown(have, max(r['best'], r['points']))); whole_before = full(had); r |= {k: int(v) for k, v in new.items()}
        for k, v in pool.items():
            r['pool'][k] = int(v)
            if not v: del r['pool'][k]
        for name, deck in r['decks'].items():   # le carte tolte escono dai mazzi, e al loro posto ne entrano altre fra quelle rimaste
            keep = []
            for k in deck:
                if keep.count(k) < r['pool'].get(k, 0): keep.append(k)
            for gone in [k for k in set(deck) for _ in range(deck.count(k) - keep.count(k))]:
                k = self.stand_in(gone, keep, r['pool'], cards, False)[0]
                if k: keep.append(k)
            r['decks'][name] = keep
        now = {k: v for k, v in had.items() if prizes.get(k, True)} | {k: int(time.time()) for k, v in prizes.items() if v and k not in had}
        # Un numero abbassato qui sotto la soglia toglie anche il suo premio: serve per le prove.
        self.climber_count(r); met = self.ladder_met(c, r, cards); now = {k: v for k, v in now.items() if k not in before or k in met}
        if whole_before and not full(now): now.pop(LAST, None)   # vale anche per il premio di chi li ha tutti
        c.execute('update users set awards=? where id=?', (json.dumps(now), uid))
        self.climber_save(c, r); return self.climber_view(c, uid)

    def climber_keep(self, c, uid, data):
        """Com'e' il giocatore adesso, per poter annullare la modifica che sta per arrivare."""
        c.execute('insert into ladder_saves(user,at,data) values(?,?,?)', (uid, int(time.time()), json.dumps(data, ensure_ascii=False)))
        c.execute('delete from ladder_saves where user=? and id not in (select id from ladder_saves where user=? order by id desc limit ?)', (uid, uid, SAVES))

    def api_admin_climber_reset(self, c, d, ip):
        """Come se non avesse mai giocato la Scalata, e senza nessun premio. Mazzi normali e Storia non si toccano."""
        uid = self.climber_id(d)
        if not c.in_transaction: c.execute('begin immediate')
        u = c.execute('select awards, badge from users where id=?', (uid,)).fetchone()
        if not u: raise self.Bad('Giocatore non trovato.')
        played = c.execute('select 1 from ladder where user=?', (uid,)).fetchone()
        if not played and u['awards'] == '{}': raise self.Bad('Non c\'è niente da azzerare.')
        self.climber_keep(c, uid, (self.climber(c, uid) if played else {}) | {'awards': json.loads(u['awards']), 'badge': u['badge'],
            'log': [dict(x) for x in c.execute('select game, at, foe, foe_points, bot, result, points, tokens from ladder_log where user=? order by id', (uid,))],
            'recipes': [dict(x) for x in c.execute('select rank, deck, won, lost, drawn, human, human_won, at from ladder_decks where user=?', (uid,))]})
        for t in ('ladder', 'ladder_log', 'ladder_notes', 'ladder_decks'): c.execute(f'delete from {t} where user=?', (uid,))
        c.execute("update users set awards='{}', news='[]', badge='' where id=?", (uid,)); return self.climber_view(c, uid)

    def api_admin_climber_story(self, c, d, ip):
        """Storia da capo, campagne e record compresi, senza le sue stelle. Non si cancella la riga: un dispositivo rimanderebbe la sua copia.
        Una Storia vuota con un numero piu' nuovo vale invece per tutti, e chi sta giocando perde il posto."""
        uid = self.climber_id(d)
        if not c.in_transaction: c.execute('begin immediate')
        u = c.execute('select awards, badge from users where id=?', (uid,)).fetchone()
        if not u: raise self.Bad('Giocatore non trovato.')
        s = c.execute('select data from stories where user=?', (uid,)).fetchone(); blank = json.dumps(NO_STORY); had = json.loads(u['awards'])
        lose = {k: v for k, v in had.items() if k in self.PRIZES}
        if not lose and (not s or s['data'] in ('', blank)): raise self.Bad('Non c\'è niente da azzerare.')
        self.climber_keep(c, uid, {'tale': s['data'] if s else '', 'awards': lose, 'badge': u['badge']})
        self.tale(c, uid, blank)
        c.execute('update users set awards=?, badge=? where id=?', (json.dumps({k: v for k, v in had.items() if k not in lose}), '' if u['badge'] in lose else u['badge'], uid))
        return self.climber_view(c, uid)

    def tale(self, c, uid, data):
        c.execute('insert or ignore into stories(user) values(?)', (uid,))
        c.execute("update stories set data=?, rev=rev+1, writer='', owner='', forced=1 where user=?", (data, uid))

    def api_admin_climber_undo(self, c, d, ip):
        """Il giocatore torna com'era prima dell'ultima modifica, duelli giocati dopo compresi."""
        uid = self.climber_id(d)
        if not c.in_transaction: c.execute('begin immediate')
        x = c.execute('select id, data from ladder_saves where user=? order by id desc limit 1', (uid,)).fetchone()
        if not x: raise self.Bad('Non c\'è niente da annullare per questo giocatore.')
        old = json.loads(x['data'])
        if 'tale' in old:   # era l'azzeramento della Storia
            self.tale(c, uid, old['tale'] or json.dumps(NO_STORY)); had = json.loads(c.execute('select awards from users where id=?', (uid,)).fetchone()['awards'])
            c.execute('update users set awards=?, badge=? where id=?', (json.dumps(had | old['awards']), old['badge'], uid))
            c.execute('delete from ladder_saves where id=?', (x['id'],)); return self.climber_view(c, uid)
        if 'log' in old:   # era un azzeramento: tornano anche i duelli e il premio scelto
            c.execute('delete from ladder_log where user=?', (uid,)); c.execute('update users set badge=? where id=?', (old['badge'], uid))
            c.execute('delete from ladder_decks where user=?', (uid,))
            for g in old.get('recipes', []): c.execute('insert into ladder_decks(user,rank,deck,won,lost,drawn,human,human_won,at) values(:user,:rank,:deck,:won,:lost,:drawn,:human,:human_won,:at)', g | {'user': uid})
            for g in old['log']: c.execute('insert into ladder_log(user,game,at,foe,foe_points,bot,result,points,tokens) values(:user,:game,:at,:foe,:foe_points,:bot,:result,:points,:tokens)', g | {'user': uid})
        if 'pool' not in old:   # non aveva mai giocato la Scalata
            c.execute('delete from ladder where user=?', (uid,)); c.execute('update users set awards=? where id=?', (json.dumps(old['awards']), uid))
            c.execute('delete from ladder_saves where id=?', (x['id'],)); return self.climber_view(c, uid)
        if not c.execute('select 1 from ladder where user=?', (uid,)).fetchone():
            cols = [q['name'] for q in c.execute('pragma table_info(ladder)') if q['name'] in old]
            c.execute(f"insert into ladder({','.join(cols)}) values({','.join('?' * len(cols))})", [json.dumps(old[k], ensure_ascii=False) if k in ('pool', 'decks') else old[k] for k in cols])
        r = self.climber(c, uid) | old; r |= {'had': sum(r['pool'].values()), 'held': r['tokens']}   # tornare indietro non e' guadagnare
        c.execute('update users set awards=? where id=?', (json.dumps(r['awards']), uid))
        self.climber_save(c, r); c.execute('delete from ladder_saves where id=?', (x['id'],)); return self.climber_view(c, uid)

    # ---- il giocatore
    def climber(self, c, uid, write=False):
        """La riga del giocatore. "write" prende il posto in scrittura prima di leggere: due richieste insieme non spendono gli stessi Token."""
        if write and not c.in_transaction: c.execute('begin immediate')
        r = c.execute('select * from ladder where user=?', (uid,)).fetchone()
        if not r: raise self.Bad('Non hai ancora iniziato la Scalata.')
        pool = json.loads(r['pool']); return dict(r) | {'pool': pool, 'decks': json.loads(r['decks']), 'had': sum(pool.values()), 'held': r['tokens']}

    def climber_count(self, r):
        """Carte e Token in piu' rispetto a quando la riga e' stata letta entrano nei totali."""
        n = sum(r['pool'].values()); r['gained'] += max(0, n - r['had']); r['earned'] += max(0, r['tokens'] - r['held']); r |= {'had': n, 'held': r['tokens']}

    def climber_save(self, c, r):
        self.climber_count(r)
        c.execute('update ladder set points=?, best=?, tokens=?, shards=?, pool=?, decks=?, chosen=?, won=?, lost=?, drawn=?, gained=?, earned=?, packs=?, crushed=?, quick=? where user=?', (r['points'], max(r['best'], r['points']),
            r['tokens'], r['shards'], json.dumps(r['pool']), json.dumps(r['decks'], ensure_ascii=False), r['chosen'], r['won'], r['lost'], r['drawn'], *(r[k] for k in COUNTS), r['user']))
        self.ladder_prizes(c, r)

    def shop(self, cards, many):
        """Le carte in vendita oggi: uguali per tutti, cambiano a mezzanotte (ora di Greenwich)."""
        day = int(time.time()) // 86400; rng = random.Random(f'negozio {day}')
        left = sorted(k for k in CARDS if cards[k]['shop'] and cards[k]['limit'] > 0); out = []
        while left and len(out) < many:
            kinds = [r for r in RARITIES if any(rarity(k) == r for k in left)]
            r = rng.choices(kinds, [{'Comune': 30, 'Non Comune': 38, 'Rara': 25, 'Segreta': 7}[x] for x in kinds])[0]
            k = rng.choice([k for k in left if rarity(k) == r]); out.append(k); left.remove(k)
        return out, (day + 1) * 86400

    # ---- carte bannate che stavano in un mazzo
    def stand_in(self, gone, deck, pool, cards, gift):
        """La carta che prende il posto di "gone": dello stesso colore, o di uno gia' nel mazzo, e di costo vicino.
        Prima fra quelle possedute; se non bastano, e "gift" lo permette, una Comune in regalo. Restituisce (carta, regalata)."""
        was = CARDS.get(gone, {'colore': '', 'costo': 4}); colours = {CARDS[k]['colore'] for k in deck}
        def far(k): x = CARDS[k]; return 0 if x['colore'] == was['colore'] else 1 if x['colore'] in colours else 2, abs(x['costo'] - was['costo']), self.dice.random()
        free = [k for k in CARDS if deck.count(k) < cards[k]['limit']]
        mine = [k for k in free if deck.count(k) < pool.get(k, 0)]
        if mine: return min(mine, key=far), False
        new = [k for k in free if rarity(k) == 'Comune'] if gift else []
        return (min(new, key=far), True) if new else (None, False)

    def ladder_over(self, decks, cards):
        return any(deck.count(k) > (cards[k]['limit'] if k in cards else 0) for deck in decks.values() for k in set(deck))

    def ladder_fix(self, c, r, cards, gift=True):
        """Toglie dai mazzi le carte bannate (o le copie di troppo) e le sostituisce una per una. Le tolte restano nella raccolta.
        Cosa e' cambiato resta scritto in ladder_notes, finche' il giocatore non lo vede."""
        for name, deck in r['decks'].items():
            keep, out = [], []
            for k in deck: (keep if k in cards and keep.count(k) < cards[k]['limit'] else out).append(k)
            if not out: continue
            old = c.execute('select data from ladder_notes where user=? and deck=?', (r['user'], name)).fetchone()
            note = json.loads(old['data']) if old else {'out': [], 'in': [], 'gift': []}
            for gone in out:
                k, new = self.stand_in(gone, keep, r['pool'], cards, gift); note['out'].append(gone)
                if k is None: continue
                if new: r['pool'][k] = r['pool'].get(k, 0) + 1
                keep.append(k); note['gift' if new else 'in'].append(k)
            r['decks'][name] = keep
            c.execute('insert or replace into ladder_notes(user,deck,data,seen) values(?,?,?,0)', (r['user'], name, json.dumps(note)))

    def climber_fit(self, c, uid, cards):
        """Il giocatore con i mazzi in regola con la ban list di adesso."""
        r = self.climber(c, uid)
        if self.ladder_over(r['decks'], cards):
            r = self.climber(c, uid, True); self.ladder_fix(c, r, cards); self.climber_save(c, r)
        return r

    def api_ladder_seen(self, c, d, u):
        """Avviso letto. Con il nome di un mazzo toglie anche il segno da quel mazzo."""
        if isinstance(d.get('deck'), str): c.execute('delete from ladder_notes where user=? and deck=?', (u['id'], d['deck']))
        else: c.execute('update ladder_notes set seen=1 where user=?', (u['id'],))
        return self.ladder_state(c, u['id'])

    def ladder_state(self, c, uid):
        n, cards = self.ladder_now(c); r = self.climber_fit(c, uid, cards); goods, until = self.shop(cards, n['shop_many'])
        log = [dict(x) for x in c.execute('select at, foe, foe_points, bot, result, points, tokens from ladder_log where user=? order by id desc limit 10', (uid,))]
        return {'started': True} | {k: r[k] for k in ('points', 'best', 'tokens', 'shards', 'pool', 'decks', 'chosen', 'won', 'lost', 'drawn')} | {
            'place': c.execute('select count(*) n from ladder where points>?', (r['points'],)).fetchone()['n'] + 1,
            'numbers': n, 'limits': {k: v['limit'] for k, v in cards.items() if v['limit'] != most_copies(k)}, 'bannable': [k for k in CARDS if cards[k]['ban'] and cards[k]['limit'] > 0],
            'packs': [k for k in CARDS if cards[k]['pack']], 'shop': goods, 'shop_until': until, 'log': log,
            'fixed': {x['deck']: json.loads(x['data']) | {'seen': bool(x['seen'])} for x in c.execute('select * from ladder_notes where user=?', (uid,)) if x['deck'] in r['decks']}}

    def api_ladder(self, c, d, u):
        if not c.execute('select 1 from ladder where user=?', (u['id'],)).fetchone(): return {'started': False, 'starters': DATA['starters'], 'numbers': self.ladder_now(c)[0]}
        out = self.ladder_state(c, u['id']); self.ladder_prizes(c, self.climber(c, u['id'])); return out   # la ban list puo' aver completato una raccolta

    def api_ladder_start(self, c, d, u):
        s = DATA['starters'].get(d.get('starter')) if isinstance(d.get('starter'), str) else None
        if not s: raise self.Bad('Mazzo di partenza non valido.')
        pool = {}
        for k in s['deck'] + s['extra']: pool[k] = pool.get(k, 0) + 1
        if not c.execute('insert or ignore into ladder(user,tokens,pool,decks,chosen,started,gained,earned) values(?,?,?,?,?,?,?,?)', (u['id'], BASE, json.dumps(pool), json.dumps({s['name']: s['deck']}), s['name'], int(time.time()), sum(pool.values()), BASE)).rowcount:
            raise self.Bad('Hai già iniziato la Scalata.')
        return self.ladder_state(c, u['id'])

    def api_ladder_decks(self, c, d, u):
        """Tutti i mazzi insieme. Possono essere incompleti: si controllano quando si gioca."""
        decks, r = d.get('decks'), self.climber(c, u['id'], True); _, cards = self.ladder_now(c)
        self.ladder_fix(c, r, cards)
        if not isinstance(decks, dict) or not 1 <= len(decks) <= MAX_DECKS: raise self.Bad(f'Puoi avere da 1 a {MAX_DECKS} mazzi.')
        for name, deck in decks.items():
            if not name.strip() or len(name) > 40 or not name.isprintable() or not isinstance(deck, list) or len(deck) > MAX_DECK or not all(isinstance(k, str) for k in deck): raise self.Bad('Mazzo non valido.')
            if any(deck.count(k) > r['pool'].get(k, 0) for k in set(deck)): raise self.Bad('Nel mazzo c\'è una carta che non hai.')
        if self.rude(c, *(k for k in decks if k not in r['decks'])): raise self.Bad('Il nome del mazzo contiene una parola non ammessa: scegline un altro.')
        # Chi manda un mazzo con una bannata (una versione vecchia del gioco) la vede sostituita, ma senza carte in regalo.
        r['decks'] = decks; self.ladder_fix(c, r, cards, False); r['chosen'] = d['chosen'] if d.get('chosen') in decks else next(iter(decks))
        for x in c.execute('select deck from ladder_notes where user=?', (r['user'],)).fetchall():
            if x['deck'] not in decks: c.execute('delete from ladder_notes where user=? and deck=?', (r['user'], x['deck']))
        self.climber_save(c, r); return self.ladder_state(c, u['id'])

    def pay(self, r, price):
        if r['tokens'] - price < BASE: raise self.Bad(f'Ti servono {price} Token oltre ai {BASE} che restano sempre tuoi.')
        r['tokens'] -= price

    def room_for(self, r, k, cards):
        if cards[k]['limit'] == 0: raise self.Bad('Questa carta è bannata dalla Scalata.')
        if r['pool'].get(k, 0) >= cards[k]['limit']: raise self.Bad('Ne hai già tutte le copie che puoi usare.')

    def card(self, d):
        k = d.get('card')
        if not isinstance(k, str) or k not in CARDS: raise self.Bad('Carta non valida.')
        return k

    def draw(self, n, cards):
        """Una carta a caso da una bustina: prima la rarita', poi la carta."""
        pools = {r: [k for k in BY_RARITY[r] if cards[k]['pack'] and cards[k]['limit'] > 0] for r in RARITIES}
        kinds = [r for r in RARITIES if pools[r] and n['odds ' + r] > 0] or [r for r in RARITIES if pools[r]]
        if not kinds: raise self.Bad('Le bustine sono vuote: riprova più tardi.')
        r = self.dice.choices(kinds, [n['odds ' + x] or 1 for x in kinds])[0]
        return self.dice.choice(pools[r])

    def api_ladder_pack(self, c, d, u):
        r = self.climber(c, u['id'], True); n, cards = self.ladder_now(c); self.pay(r, n['pack'])
        got = [self.draw(n, cards) for _ in range(5)]
        for k in got: r['pool'][k] = r['pool'].get(k, 0) + 1
        r['packs'] += 1
        self.climber_save(c, r); return self.ladder_state(c, u['id']) | {'got': got}

    def api_ladder_buy(self, c, d, u):
        k = self.card(d); r = self.climber(c, u['id'], True); n, cards = self.ladder_now(c)
        if k not in self.shop(cards, n['shop_many'])[0]: raise self.Bad('Questa carta oggi non è in vendita.')
        self.room_for(r, k, cards); self.pay(r, n['price ' + rarity(k)]); r['pool'][k] = r['pool'].get(k, 0) + 1
        self.climber_save(c, r); return self.ladder_state(c, u['id']) | {'got': [k]}

    def api_ladder_craft(self, c, d, u):
        """Si crea qualsiasi carta, anche bannata, e quante copie si vuole: il limite vale solo nei mazzi."""
        k = self.card(d); r = self.climber(c, u['id'], True); n, _ = self.ladder_now(c)
        price = n['craft ' + rarity(k)]
        if r['shards'] < price: raise self.Bad(f'Ti servono {price} Frammenti.')
        r['shards'] -= price; r['pool'][k] = r['pool'].get(k, 0) + 1
        self.climber_save(c, r); return self.ladder_state(c, u['id']) | {'got': [k]}

    def api_ladder_shard(self, c, d, u):
        """Sbriciola delle copie: {carta: quante}. Quelle usate in un mazzo non si toccano."""
        what, r = d.get('cards'), self.climber(c, u['id'], True); n, _ = self.ladder_now(c)
        if not isinstance(what, dict) or not what: raise self.Bad('Carta non valida.')
        gain = 0
        for k, many in what.items():
            if k not in CARDS or isinstance(many, bool) or not isinstance(many, (int, float)) or many != int(many) or not 1 <= many <= r['pool'].get(k, 0): raise self.Bad('Carta non valida.')
            many = int(many)
            if r['pool'][k] - many < max([0] + [deck.count(k) for deck in r['decks'].values()]): raise self.Bad(f"{CARDS[k]['nome']} è in un tuo mazzo: prima toglila da lì.")
            r['pool'][k] -= many; r['crushed'] += many; gain += many * n['shard ' + rarity(k)]
            if not r['pool'][k]: del r['pool'][k]
        if sum(r['pool'].values()) < MIN_DECK: raise self.Bad(f'Devono restarti almeno {MIN_DECK} carte.')
        r['shards'] += gain; self.climber_save(c, r); return self.ladder_state(c, u['id']) | {'gain': gain}

    def api_ladder_top(self, c, d, u):
        rows = c.execute('select u.username, u.name, u.avatar, u.awards, u.badge, l.points, l.tokens, l.won, l.lost, l.drawn from ladder l join users u on u.id=l.user order by l.points desc, l.won desc, l.started limit 100').fetchall()
        rx = self.rx(c)
        return {'top': [dict(x) | {'name': words.veil(x['name'], rx), 'awards': list(json.loads(x['awards']))} | self.badge(x['badge'], json.loads(x['awards']), x['points']) for x in rows]}

    def ladder_badge(self, c, uid):
        """Cio' che si vede nei profili. None se non ha mai giocato la Scalata."""
        r = c.execute('select points, best, tokens, won, lost, drawn from ladder where user=?', (uid,)).fetchone()
        return dict(r) | {'reached': self.ladder_reached(c, uid)} if r else None

    def ladder_reached(self, c, uid):
        """Quando e' arrivato per la prima volta a ogni gradino, da Bronzo I in su. Si ricava dai duelli giocati."""
        out, points = [c.execute('select started from ladder where user=?', (uid,)).fetchone()['started']], 0
        for x in c.execute('select at, points from ladder_log where user=? order by id', (uid,)):
            points += x['points']
            while len(out) < len(DIVISIONS) * 3 and points >= len(out) * STEP: out.append(x['at'])
        return out

    def ladder_dump(self, c, uid):
        """Per l'esportazione dei dati."""
        if not self.ladder_badge(c, uid): return None
        r = self.climber(c, uid); del r['user'], r['had'], r['held']
        return r | {'partite': [dict(x) for x in c.execute('select at, foe, bot, result, points, tokens from ladder_log where user=? order by id', (uid,))],
            'mazzi_giocati': [dict(x) | {'deck': json.loads(x['deck'])} for x in c.execute('select rank, deck, won, lost, drawn from ladder_decks where user=?', (uid,))]}

    # ---- richieste del server di gioco
    def deck_problem(self, deck, pool, cards):
        """Meno di 25 carte vanno bene solo se, tolte le bannate, non se ne possiedono altre."""
        if any(deck.count(k) > min(pool.get(k, 0), cards[k]['limit']) for k in set(deck)): return 'Il mazzo ha carte bannate o troppe copie: sistemalo.'
        have = sum(min(v, cards[k]['limit']) for k, v in pool.items() if k in CARDS)
        if len(deck) < min(MIN_DECK, have): return f'Il mazzo deve avere almeno {min(MIN_DECK, have)} carte.'
        return ''

    def internal_ladder_enter(self, c, d):
        n, cards = self.ladder_now(c); r = self.climber_fit(c, int(d['user']), cards)
        deck = r['decks'].get(r['chosen'], [])
        bad = self.deck_problem(deck, r['pool'], cards)
        if bad: raise self.Bad(bad)
        return {'points': r['points'], 'tokens': r['tokens'], 'deck': deck, 'pool': r['pool'], 'limits': {k: v['limit'] for k, v in cards.items()},
            'bots': bool(n['bots']), 'times': {k: n[k] for k in ('turn_min', 'ban_secs', 'edit_secs')},
            'bannable': [k for k in CARDS if cards[k]['ban'] and cards[k]['limit'] > 0]}

    def internal_ladder_bot(self, c, d):
        """Un avversario finto del livello del giocatore. A volte (bot_decks) usa il mazzo di un giocatore vero dello stesso rank."""
        r = self.climber(c, int(d['user'])); n, cards = self.ladder_now(c)
        if not n['bots']: return {'off': True}   # spenti dall'amministratore, anche se la ricerca era gia' partita
        div = division(r['points']); dice = self.dice
        for _i in range(20):
            name = (dice.choice(NAMES) + dice.choice(['', '_', '']) + dice.choice(NICKS) + dice.choice(TAILS))[:16]
            if not c.execute('select 1 from users where username=? or name=? collate nocase', (name, name)).fetchone(): break
        deck = dice.choice(DATA['bots'][div])
        if dice.random() * 10 < n['bot_decks']:
            low, high = div * STEP * 3, (div + 1) * STEP * 3 if div < 4 else 10**9
            rows = c.execute('select decks, chosen, pool from ladder where user<>? and points>=? and points<? and won>0 order by random() limit 5', (r['user'], low, high)).fetchall()
            for x in rows:
                theirs = json.loads(x['decks']).get(x['chosen'], [])
                if len(theirs) >= MIN_DECK and not self.deck_problem(theirs, json.loads(x['pool']), cards): deck = theirs; break
        # I livelli di core/thinker.gd: 0 Facile, 1 Normale, 2 Spietata, 3 Cheater
        brain = dice.choices([0, 1, 2, 3], [[1, 9, 0, 0], [0, 1, 0, 0], [0, 1, 1, 0], [0, 0, 1, 0], [0, 0, 0, 1]][div])[0]
        return {'name': name, 'avatar': dice.choice(list(CARDS)), 'deck': deck, 'brain': brain,
            'points': max(div * STEP * 3, r['points'] + dice.randint(-40, 40)), 'tokens': max(BASE, min(MOST, r['tokens']) + dice.randint(-3, 3))}

    def internal_ladder_end(self, c, d):
        """Risultato di una partita: {game, turns, quit, players: [{user, result, foe, foe_points, bot, deck, e foe_deck se e' un bot}]}. Ripeterlo non cambia niente."""
        if not c.in_transaction: c.execute('begin immediate')
        n, _ = self.ladder_now(c)
        for p in d['players']:
            row = c.execute('select 1 from ladder where user=?', (int(p['user']),)).fetchone()
            if not row or c.execute('select 1 from ladder_log where user=? and game=?', (int(p['user']), str(d['game']))).fetchone(): continue
            r = self.climber(c, int(p['user'])); res = int(p['result']); gap = max(-8, min(8, int((int(p['foe_points']) - r['points']) / 25)))
            # Battere chi sta piu' in alto vale di piu', perdere contro di lui costa meno.
            dp = {1: max(1, n['win_points'] + gap), 0: 0, -1: -max(0, n['lose_points'] + n['lose_more'] * division(r['points']) - gap)}[res]
            dt = {1: n['win_tokens'], 0: 0, -1: -n['lose_tokens']}[res]
            points, tokens = max(0, r['points'] + dp), max(BASE, r['tokens'] + dt)
            c.execute('insert into ladder_log(user,game,at,foe,foe_points,bot,result,points,tokens) values(?,?,?,?,?,?,?,?,?)', (r['user'], str(d['game'])[:40], int(time.time()),
                str(p['foe'])[:16], int(p['foe_points']), int(bool(p['bot'])), res, points - r['points'], tokens - r['tokens']))
            self.ladder_played(c, r['user'], division(r['points']), p.get('deck'), res, not p['bot'])
            if p['bot']: self.ladder_played(c, None, division(r['points']), p.get('foe_deck'), -res, False)
            r['points'], r['tokens'] = points, tokens; r[{1: 'won', 0: 'drawn', -1: 'lost'}[res]] += 1
            if res == 1 and 1 <= d.get('turns', 0) <= self.prize_goals(c)['quick1'][1] and d.get('quit') is not True: r['quick'] += 1   # se l'altro abbandona non vale
            self.climber_save(c, r)
        return {}
