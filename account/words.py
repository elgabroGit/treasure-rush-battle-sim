"""Parole vietate: nei nomi e nei profili si rifiutano, nella chat si coprono con gli asterischi.
Di base c'e' la lista qui sotto; l'amministratore aggiunge e toglie dal pannello. Come si scrive una voce:
  parola     solo quella parola          parola*    anche come inizio (cazzata)
  *parola*   anche dentro altre parole   due parole  anche attaccate
Le grafie simili si riconoscono da sole: accenti, numeri al posto delle lettere, lettere ripetute, punti in mezzo.
Il conto si fa solo qui: net/server.gd riceve l'espressione gia' pronta con /internal/words."""
import functools, json, re, time

BASE = """*cazz* *merd* *minchi* *stronz* *fancul* *coglion* *puttan* culo culi figa fighe fica fiche troia troie troion* troiett* zoccola zoccole
bocchin* pompin* mignott* bagasci* ricchion* frocio froci frocia frocetto negro negri negra ritardat* mongoloid* handicappat* rottinculo
porco dio dio porco dio cane dio bestia dio merda porca madonna madonna puttana hitler sieg heil
fuck* *motherfuck* shit* bitch* cunt* *nigger* nigga* faggot* whore* asshole* dickhead* retarded""".replace('\n', ' ')
PAIRS = ('porco dio', 'dio porco', 'dio cane', 'dio bestia', 'dio merda', 'porca madonna', 'madonna puttana', 'sieg heil')
for p in PAIRS: BASE = BASE.replace(p, p.replace(' ', '_'))
BASE = [w.replace('_', ' ') for w in BASE.split()]

L = 'a-zA-Zà-öø-ÿÀ-ÖØ-ß'          # lettere, accentate comprese
LIKE = {'a': 'aàáâãä@4', 'b': 'b8', 'c': 'ckç', 'e': 'eèéêë3€', 'g': 'g9', 'i': 'iìíîï1!|', 'k': 'kc', 'l': 'l1|', 'o': 'oòóôõö0', 's': 's5$', 't': 't7', 'u': 'uùúûü', 'z': 'z2'}
SCHEMA = 'create table if not exists words(word text primary key, used integer not null);'   # used 0: voce di base tolta

def one(word):
    """L'espressione di una voce. Vale in Python e in Godot."""
    body = word.strip('*'); chars = [(f'[{LIKE[x]}]' if x in LIKE else x) + '+' for x in body if x != ' ']
    joins = [r'[^\w\s]*_*' for _ in chars]; spaced = [r'[\W_]+' for _ in chars]
    n = -1
    for x in body:   # tra due parole di una voce ci puo' essere qualsiasi spazio
        if x == ' ': joins[n] = r'[\W_]*'
        else: n += 1
    def chain(j): return ''.join(c + (j[i] if i < len(chars) - 1 else '') for i, c in enumerate(chars))
    head = '' if word.startswith('*') else f'(?<![{L}])'
    tail = f'[{L}]*' if word.endswith('*') else f'(?![{L}])'
    grow = f'[{L}]*' if word.startswith('*') else ''   # nella chat si copre tutta la parola
    out = grow + head + chain(joins) + tail
    return out + f'|(?<![{L}])' + chain(spaced) + f'(?![{L}])'   # c a z z o

def pattern(words): return '(?i)(?:' + '|'.join(one(w) for w in sorted(words)) + ')' if words else ''

@functools.lru_cache(4)
def compiled(words): return re.compile(pattern(words)) if words else None
def split(t): return re.sub('([a-zà-ÿ])([A-Z])', r'\1 \2', t)   # BellaFiga: anche le parole attaccate con la maiuscola

def veil(t, rx):
    """Le parole vietate diventano asterischi."""
    if not rx or not t: return t
    t = rx.sub(lambda m: '*' * len(m[0]), t)
    return '*' * len(t) if rx.search(split(t)) else t

def veil_names(d, rx):
    """Lo stesso per i nomi dei mazzi, che devono restare diversi tra loro."""
    out = {}
    for k, v in d.items():
        new = name = veil(k, rx); n = 2
        while name in out or (name != k and name in d): name = f'{new[:36]} {n}'; n += 1
        out[name] = v
    return out


class Words:
    """Si unisce ad App di account/server.py."""
    def words(self, c):
        mine = {r['word']: r['used'] for r in c.execute('select * from words')}
        return sorted({w for w in BASE if mine.get(w, 1)} | {w for w, used in mine.items() if used})

    def rude(self, c, *texts, words=None):
        rx = self.rx(c) if words is None else compiled(tuple(words))
        return bool(rx) and any(rx.search(t) or rx.search(split(t)) for t in texts)

    def rx(self, c): return compiled(tuple(self.words(c)))

    def rude_fields(self, c, u, words=None):
        """Dove un giocatore ha scritto parole vietate. "u": nome utente, nome, profilo e mazzi."""
        names = lambda k: list(json.loads(u.get(k) or '{}'))
        return [what for what, texts in (('nome utente', [u['username']]), ('nome', [u['name']]), ('descrizione', [u['bio']]), ('città', [u['place']]),
            ('carta preferita', [u['favorite']]), ('mazzi', names('decks')), ('mazzi della Scalata', names('climb'))) if self.rude(c, *texts, words=words)]

    def api_admin_veil(self, c, d, ip):
        """Copre con gli asterischi cio' che un giocatore ha scritto. Il nome utente no: gli serve per entrare."""
        self.admin(d); rx = self.rx(c)
        if not isinstance(d.get('user'), (int, float)): raise self.Bad('Richiesta non valida.')
        u = c.execute('select * from users where id=?', (int(d['user']),)).fetchone()
        if not u: raise self.Bad('Giocatore non trovato.')
        c.execute('update users set name=?, bio=?, place=?, favorite=?, decks=? where id=?', (*(veil(u[k], rx) for k in ('name', 'bio', 'place', 'favorite')),
            json.dumps(veil_names(json.loads(u['decks']), rx), ensure_ascii=False), u['id']))
        r = c.execute('select decks, chosen from ladder where user=?', (u['id'],)).fetchone()
        if r:
            old = json.loads(r['decks']); new = veil_names(old, rx)
            c.execute('update ladder set decks=?, chosen=? where user=?', (json.dumps(new, ensure_ascii=False), list(new)[list(old).index(r['chosen'])], u['id']))
        return {'text': 'Parole coperte.'}

    def decent(self, c, what, *texts):
        if self.rude(c, *texts): raise self.Bad(f'{what} contiene una parola non ammessa: scegline un\'altra.' if what == 'Il nome' else f'{what} contiene una parola non ammessa.')

    def internal_words(self, c, d): return {'chat': pattern(self.words(c))}

    def api_admin_words(self, c, d, ip):
        """Senza altro: l'elenco. "add" e "remove": una voce da aggiungere o togliere."""
        self.admin(d)
        for k, used in (('add', 1), ('remove', 0)):
            if k not in d: continue
            w = re.sub(' +', ' ', d[k].strip().lower()) if isinstance(d[k], str) else ''
            if not re.fullmatch(r'\*?[a-zà-öø-ÿ]+( [a-zà-öø-ÿ]+)*\*?', w) or not 3 <= len(w.strip('*')) <= 30: raise self.Bad('Scrivi una parola di almeno 3 lettere, senza numeri. Un asterisco all\'inizio o alla fine vale "qualsiasi lettera".')
            c.execute('insert or replace into words values(?,?)', (w, used))
        return {'words': self.words(c)}
