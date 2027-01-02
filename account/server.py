#!/usr/bin/env python3
"""Account di Treasure Rush: registrazione, accesso, profili, mazzi e storico delle partite.
Solo libreria standard di Python (3.10+). Sta dietro nginx, che espone soltanto /api/.

  python account/server.py --port 8788 --db account.db [--mail-dir cartella]

Le password non si salvano: resta solo un'impronta scrypt, da cui non si torna indietro. Anche di sessioni,
biglietti e codici email si salva solo l'impronta. /internal/ e' per il server di gioco, con la chiave.
ADMIN_HASH e' l'impronta della password del pannello amministratore: la mette "sudo treasure-admin" sulla VPS.
Variabili: INTERNAL_KEY, ADMIN_HASH, SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS, MAIL_FROM, WEB_ORIGIN, GOOGLE_SECRET."""
import argparse, hashlib, hmac, json, os, re, secrets, smtplib, sqlite3, sys, threading, time, traceback, urllib.parse
from email.message import EmailMessage
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gauth, ladder, people, words

DAY = 86400
SESSION_S = 90 * DAY
CODE_S = 1800                    # durata dei codici mandati per email
TICKET_S = 60
MAX_BODY = 300_000
ADMIN_S = 12 * 3600              # poi il pannello amministratore chiede di nuovo la password
COPIES = 5                       # copie del database, fatte quando si entra nel pannello: la 1 e' la piu' recente
ACT_S = 2 * 3600                 # quanto dura "Impersona"
MAX_TUNING = 100_000
MAX_STORY = 100_000
STORY_LIVE_S = 120               # senza notizie da un dispositivo per questo tempo, la sua Storia e' considerata chiusa
PUBLIC = ['bio', 'place', 'favorite', 'stats', 'matches']   # cosa si puo' mostrare agli altri
# Premi: nome e condizione sul salvataggio della Storia. Una volta vinti restano, anche se poi la Storia si allunga.
AWARDS = {'story': lambda s: num(s.get('best')) >= 21 or s.get('phase') == 'end',
          'dark': lambda s: num(s.get('dark_best')) >= 10 or s.get('phase') == 'segreta:end'}
# Colonne aggiunte a "users" dopo la prima versione
LATER = {'avatar': "text not null default ''", 'awards': "text not null default '{}'", 'google': "text not null default ''", 'accepted': 'integer not null default 0',
    'badge': "text not null default ''", 'news': "text not null default '[]'"}   # premio mostrato accanto al nome; premi non ancora annunciati
SCHEMA = """
create table if not exists users(id integer primary key, username text unique collate nocase not null,
  email text unique collate nocase not null, pw text not null, name text not null, bio text not null default '',
  place text not null default '', favorite text not null default '', shown text not null default '["bio","stats"]',
  verified integer not null default 0, decks text not null default '{}', created integer not null);
create table if not exists sessions(hash text primary key, user integer not null references users on delete cascade,
  created integer not null, seen integer not null);
create table if not exists codes(user integer not null references users on delete cascade, kind text not null,
  hash text not null, email text not null, expires integer not null, tries integer not null default 0, primary key(user, kind));
create table if not exists matches(id integer primary key, at integer not null, p0 integer references users on delete set null,
  p1 integer references users on delete set null, winner integer not null, turns integer not null, secs integer not null,
  reason text not null, rules text not null);
create table if not exists stories(user integer primary key references users on delete cascade, data text not null default '',
  rev integer not null default 0, writer text not null default '', owner text not null default '', device text not null default '',
  label text not null default '', seen integer not null default 0, forced integer not null default 0);
create table if not exists tuning(id integer primary key autoincrement, at integer not null, data text not null);
create index if not exists m0 on matches(p0, at); create index if not exists m1 on matches(p1, at);
"""


# Cosa l'amministratore non puo' fare mentre impersona un giocatore: sono scelte che spettano solo a lui
PERSONAL = {'password', 'email', 'verify', 'resend', 'export', 'delete'}


class Bad(Exception):
    """Errore da mostrare al giocatore."""
    def __init__(self, text, code=400):
        super().__init__(text); self.code = code


ladder.Ladder.Bad = Bad
people.People.Bad = Bad
people.People.ACT_S = ACT_S
gauth.Google.Bad = Bad
words.Words.Bad = Bad

def num(v): return v if isinstance(v, (int, float)) and not isinstance(v, bool) else 0

def digest(s): return hashlib.sha256(s.encode()).hexdigest()

SCRYPT = threading.Semaphore(3)  # ogni calcolo usa 32 MB: pochi per volta, o la memoria del server finisce
def scrypt(pw, salt):
    with SCRYPT:
        return hashlib.scrypt(pw.encode(), salt=salt, n=2**15, r=8, p=1, maxmem=2**26).hex()

def hash_pw(pw):
    salt = secrets.token_bytes(16); return salt.hex() + '$' + scrypt(pw, salt)

def check_pw(pw, stored):
    if not stored: check_pw(pw, NOBODY); return False   # entra solo con Google: nessuna password va bene
    salt, h = stored.split('$'); return hmac.compare_digest(scrypt(pw, bytes.fromhex(salt)), h)

NOBODY = hash_pw(secrets.token_hex(8))   # per rispondere con lo stesso tempo anche se l'utente non esiste


# ---------------------------------------------------------------- controlli su cio' che arriva
def text(d, key, longest, lines=False):
    v = d.get(key, '')
    if not isinstance(v, str): raise Bad('Richiesta non valida.')
    v = ''.join(c for c in v if c.isprintable() or (lines and c == '\n')).strip()
    if len(v) > longest: raise Bad(f'Testo troppo lungo: massimo {longest} caratteri.')
    return v

def username(d):
    v = text(d, 'username', 16)
    if not re.fullmatch(r'[A-Za-z0-9_-]{3,16}', v): raise Bad('Nome utente: da 3 a 16 lettere, numeri, - o _.')
    return v

gauth.Google.username = staticmethod(username)

def email(d):
    v = text(d, 'email', 120)
    if not re.fullmatch(r'[^@\s<>",;]+@[^@\s<>",;]+\.[A-Za-z]{2,}', v) or not v.isascii(): raise Bad('Email non valida.')
    return v

def password(d, key='password'):
    v = d.get(key)
    if not isinstance(v, str) or not 8 <= len(v) <= 200: raise Bad('La password deve avere almeno 8 caratteri.')
    return v


# ---------------------------------------------------------------- limiti contro chi tira a indovinare
class Limiter:
    def __init__(self): self.hits, self.lock = {}, threading.Lock()
    def hit(self, key, most, secs):
        now = time.time()
        with self.lock:
            if len(self.hits) > 20000:
                self.hits = {k: v for k, v in self.hits.items() if v and v[-1] > now - 3600}
            h = self.hits[key] = [t for t in self.hits.get(key, []) if t > now - secs]
            if len(h) >= most:
                wait = max(1, round((h[-most] + secs - now) / 60))
                raise Bad('Troppi tentativi: riprova tra ' + ('un minuto.' if wait == 1 else f'{wait} minuti.'), 429)
            h.append(now)
    def clear(self, key):
        with self.lock: self.hits.pop(key, None)


class App(ladder.Ladder, people.People, gauth.Google, words.Words):
    def __init__(self, db, mail_dir=None):
        self.path, self.mail_dir, self.limit = db, mail_dir, Limiter()
        self.key = os.environ.get('INTERNAL_KEY', '')
        self.admin_hash, self.admins = os.environ.get('ADMIN_HASH', ''), {}
        self.tickets, self.lock = {}, threading.Lock()
        self.beats, self.tables = {}, {'at': 0}   # chi c'e' adesso: account/people.py
        self.copying, self.copy_failed = threading.Lock(), False
        self.google_setup()
        with self.db() as c:
            c.executescript('pragma journal_mode=wal;' + SCHEMA + ladder.SCHEMA + people.SCHEMA + words.SCHEMA)
            have = {r['name'] for r in c.execute('pragma table_info(users)')}
            for k in LATER.keys() - have: c.execute(f'alter table users add column {k} {LATER[k]}')
            if 'until' not in {r['name'] for r in c.execute('pragma table_info(sessions)')}: c.execute('alter table sessions add column until integer not null default 0')
            c.execute("create unique index if not exists g0 on users(google) where google<>''")
            if 'awards' not in have:   # chi aveva gia' vinto la Storia riceve subito il suo premio
                for r in c.execute("select user, data from stories where data<>''").fetchall(): self.award(c, r['user'], json.loads(r['data']))
            self.ladder_setup(c)

    def db(self):
        c = sqlite3.connect(self.path, timeout=10); c.row_factory = sqlite3.Row
        c.execute('pragma foreign_keys=on'); return c

    # ---- copie di sicurezza
    def copy_db(self):
        """Copia tutto il database e fa scorrere le precedenti. Un errore non impedisce di entrare: il pannello lo dice."""
        new = self.path + '.copia-nuova'
        with self.copying:
            try:
                if os.path.exists(new): os.remove(new)
                a = sqlite3.connect(self.path, timeout=10); b = sqlite3.connect(new)
                try: a.backup(b); b.execute('pragma journal_mode=delete')   # un file solo, senza quelli accanto
                finally: a.close(); b.close()
                os.chmod(new, 0o600)
                for i in range(COPIES, 1, -1):
                    if os.path.exists(f'{self.path}.copia-{i - 1}'): os.replace(f'{self.path}.copia-{i - 1}', f'{self.path}.copia-{i}')
                os.replace(new, self.path + '.copia-1'); self.copy_failed = False
            except (OSError, sqlite3.Error): traceback.print_exc(); self.copy_failed = True

    def copies(self):
        """Le date delle copie, dalla piu' recente."""
        out = []
        for i in range(1, COPIES + 1):
            try: out.append(int(os.stat(f'{self.path}.copia-{i}').st_mtime))
            except OSError: pass
        return out

    # ---- posta
    def mail(self, to, subject, body):
        m = EmailMessage(); m['To'] = to; m['Subject'] = subject
        m['From'] = os.environ.get('MAIL_FROM', 'Treasure Rush <noreply@localhost>'); m.set_content(body)
        if self.mail_dir:   # prove sul PC
            os.makedirs(self.mail_dir, exist_ok=True)
            with open(os.path.join(self.mail_dir, to + '.txt'), 'w', encoding='utf-8') as f: f.write(body)
            return
        def send():
            try:
                port = int(os.environ.get('SMTP_PORT', '587'))
                kind = smtplib.SMTP_SSL if port == 465 else smtplib.SMTP
                with kind(os.environ['SMTP_HOST'], port, timeout=20) as s:
                    if port == 587: s.starttls()
                    if os.environ.get('SMTP_USER'): s.login(os.environ['SMTP_USER'], os.environ['SMTP_PASS'])
                    s.send_message(m)
            except Exception as e:   # mai l'indirizzo nei registri
                print('Email non inviata:', type(e).__name__, file=sys.stderr, flush=True)
        threading.Thread(target=send, daemon=True).start()

    def send_code(self, c, user, kind, to):
        code = f'{secrets.randbelow(10**6):06d}'
        c.execute('insert or replace into codes values(?,?,?,?,?,0)', (user['id'], kind, digest(f"{user['id']}{kind}{code}"), to, int(time.time()) + CODE_S))
        c.commit()
        what = 'confermare la tua email' if kind == 'verify' else 'scegliere una nuova password'
        self.mail(to, f'Treasure Rush: codice {code}', f"Ciao {user['username']},\n\nil codice per {what} è:\n\n    {code}\n\n"
            'Scrivilo nel gioco entro 30 minuti. Se non l\'hai chiesto tu, ignora questa email: non cambia nulla.\n')

    def use_code(self, c, uid, kind, d):
        """Controlla un codice e restituisce l'email a cui era stato mandato."""
        r = c.execute('select * from codes where user=? and kind=?', (uid, kind)).fetchone()
        if not r or r['expires'] < time.time() or r['tries'] >= 5: raise Bad('Codice scaduto: chiedine un altro.')
        c.execute('update codes set tries=tries+1 where user=? and kind=?', (uid, kind)); c.commit()
        if not hmac.compare_digest(r['hash'], digest(f"{uid}{kind}{text(d, 'code', 12)}")): raise Bad('Codice sbagliato.')
        c.execute('delete from codes where user=? and kind=?', (uid, kind))
        return r['email']

    # ---- sessioni
    def login_as(self, c, uid, until=0):
        """until: fine dell'accesso, solo per l'amministratore che impersona un giocatore."""
        t = secrets.token_urlsafe(32); now = int(time.time())
        c.execute('delete from sessions where until>0 and until<?', (now,))
        c.execute('insert into sessions(hash,user,created,seen,until) values(?,?,?,?,?)', (digest(t), uid, now, now, until))
        return {'token': t, 'me': self.me(c, uid)}

    def user(self, c, token):
        now = int(time.time())
        r = c.execute('select u.*, s.seen, s.created entered, s.until acting from sessions s join users u on u.id=s.user where s.hash=? and s.seen>? and (s.until=0 or s.until>?)', (digest(token or ''), now - SESSION_S, now)).fetchone()
        if not r: raise Bad('Accesso scaduto: entra di nuovo.', 401)
        if now - r['seen'] > 3600: c.execute('update sessions set seen=? where hash=?', (now, digest(token)))
        return r

    # ---- premi
    def award(self, c, uid, story):
        self.give(c, uid, [k for k, won in AWARDS.items() if won(story)])

    def give(self, c, uid, keys):
        """Assegna i premi che non ha ancora. Restano in "news" finche' il gioco non li ha annunciati."""
        u = c.execute('select awards, news from users where id=?', (uid,)).fetchone(); have = json.loads(u['awards'])
        new = [k for k in keys if k not in have]
        if ladder.LAST not in have:   # con l'ultimo premio, o l'ultimo stemma, arriva quello di chi li ha tutti
            n, top = self.crown(have.keys() | set(new), self.ladder_best(c, uid) if {*AWARDS} <= have.keys() | set(new) else None)
            if n == top: new.append(ladder.LAST)
        if new: c.execute('update users set awards=?, news=? where id=?', (json.dumps(have | {k: int(time.time()) for k in new}), json.dumps(json.loads(u['news']) + new), uid))

    def news(self, c, uid):
        u = c.execute('select awards, news from users where id=?', (uid,)).fetchone()
        if not u or u['news'] == '[]': return []
        have = json.loads(u['awards']); return [k for k in json.loads(u['news']) if k in have]

    def api_news_seen(self, c, d, u):
        seen = d.get('keys')
        if not isinstance(seen, list): raise Bad('Richiesta non valida.')
        c.execute('update users set news=? where id=?', (json.dumps([k for k in json.loads(u['news']) if k not in seen]), u['id'])); return {}

    def api_badge(self, c, d, u):
        """Il premio da mostrare accanto al nome: uno di quelli vinti, "rank", "none" oppure vuoto (sceglie il gioco)."""
        v = text(d, 'badge', 20)
        if v not in ('', 'none') and v not in json.loads(u['awards']) and not (v == 'rank' and self.ladder_points(c, u['id']) is not None): raise Bad('Non hai ancora questo premio.')
        c.execute('update users set badge=? where id=?', (v, u['id'])); return {'me': self.me(c, u['id'])}

    @staticmethod
    def badge(choice, have, points):
        """Cosa si vede davvero. Senza una scelta: il premio di chi li ha tutti, la stella piu' difficile, poi il rank. "points" e' None se non gioca la Scalata."""
        if choice == 'none': return {'badge': ''}
        if choice not in have: choice = 'rank' if choice == 'rank' and points is not None else next((k for k in (ladder.LAST, 'dark', 'story') if k in have), 'rank')
        if choice != 'rank': return {'badge': choice}
        return {'badge': 'rank', 'rank': points} if points is not None else {'badge': ''}

    # ---- cosa si vede
    def stats(self, c, uid):
        """Solo le stanze online libere: i duelli della Scalata, anche tra persone, li conta gia' ladder_badge."""
        r = c.execute('select count(*) n, sum(case when (p0=:u and winner=0) or (p1=:u and winner=1) then 1 else 0 end) w, sum(winner=-1) d from matches where (p0=:u or p1=:u) and json_extract(rules, \'$.ladder\') is null', {'u': uid}).fetchone()
        w, d = r['w'] or 0, r['d'] or 0
        return {'played': r['n'], 'won': w, 'drawn': d, 'lost': r['n'] - w - d}

    def matches(self, c, uid, most):
        out, rx = [], self.rx(c)
        for m in c.execute('select m.*, a.username u0, b.username u1, a.name n0, b.name n1 from matches m left join users a on a.id=m.p0 left join users b on b.id=m.p1 where m.p0=:u or m.p1=:u order by m.at desc, m.id desc limit :n', {'u': uid, 'n': most}):
            i = 0 if m['p0'] == uid else 1
            out.append({'at': m['at'], 'result': 'patta' if m['winner'] < 0 else ('vinta' if m['winner'] == i else 'persa'), 'foe': m[f'u{1-i}'] or '',
                'foe_name': words.veil(m[f'n{1-i}'], rx) or 'Giocatore eliminato', 'turns': m['turns'], 'secs': m['secs'], 'reason': m['reason'], 'rules': json.loads(m['rules'])})
        return out

    def me(self, c, uid):
        u = c.execute('select * from users where id=?', (uid,)).fetchone()
        return {k: u[k] for k in ('username', 'email', 'name', 'bio', 'place', 'favorite', 'created', 'avatar', 'badge')} | {
            'progress': self.ladder_progress(c, uid, json.loads(u['awards'])), 'face': self.badge(u['badge'], json.loads(u['awards']), self.ladder_points(c, uid)), 'awards': json.loads(u['awards']),
            'google': bool(u['google']), 'password': bool(u['pw']),
            'verified': bool(u['verified']), 'shown': json.loads(u['shown']), 'stats': self.stats(c, uid), 'ladder': self.ladder_badge(c, uid), 'decks': len(json.loads(u['decks']))}

    # ---- richieste del gioco: api_<nome>(connessione, dati, utente) ; quelle in OPEN non chiedono l'accesso
    OPEN = {'register', 'login', 'forgot', 'reset', 'tuning', 'admin_login', 'admin_save', 'admin_undo', 'admin_ladder', 'admin_ladder_save', 'admin_ladder_undo', 'admin_climber', 'admin_climber_save', 'admin_climber_start', 'admin_climber_undo', 'admin_climber_reset', 'admin_climber_story', 'admin_ladder_recipes', 'ways', 'google_poll', 'google_register', 'played', 'alive', 'admin_live', 'admin_people', 'admin_games', 'admin_delete', 'admin_words', 'admin_veil', 'admin_profile', 'admin_act'}

    # ---- valori della Storia: li leggono tutti, li cambia solo l'amministratore. Restano tutte le versioni.
    def api_tuning(self, c, d, ip):
        self.seen(c, d, ip); return self.tuning(c)

    def tuning(self, c):
        r = c.execute('select id, at, data from tuning order by id desc limit 1').fetchone()
        return {'rev': r['id'], 'at': r['at'], 'tuning': json.loads(r['data'])} if r else {'rev': 0, 'at': 0, 'tuning': {}}

    def api_admin_login(self, c, d, ip):
        if not self.admin_hash: raise Bad('Password non ancora scelta: sulla VPS lancia  sudo treasure-admin', 403)
        pw = d.get('password')
        if not isinstance(pw, str) or len(pw) > 200: raise Bad('Richiesta non valida.')
        self.limit.hit('admin' + ip, 8, 900)
        if not check_pw(pw, self.admin_hash): raise Bad('Password sbagliata.', 403)
        self.limit.clear('admin' + ip); self.copy_db()
        t = secrets.token_urlsafe(32); now = time.time()
        with self.lock:
            self.admins = {k: v for k, v in self.admins.items() if v > now}; self.admins[digest(t)] = now + ADMIN_S
        return {'admin': t} | self.tuning(c)

    def admin(self, d):   # 403 e non 401: con 401 il gioco uscirebbe anche dall'account del giocatore
        with self.lock: ok = self.admins.get(digest(text(d, 'admin', 100)), 0) > time.time()
        if not ok: raise Bad('Accesso da amministratore scaduto: rimetti la password.', 403)

    def api_admin_save(self, c, d, ip):
        self.admin(d); t = d.get('tuning')
        if not isinstance(t, dict) or not set(t) <= {'stages', 'phases', 'cards', 'tales', 'prizes', 'music'} or not all(isinstance(v, dict) and all(isinstance(x, dict) for x in v.values()) for v in t.values()):
            raise Bad('Valori non validi.')
        raw = json.dumps(t, ensure_ascii=False)
        if len(raw) > MAX_TUNING: raise Bad('Valori non validi.')
        c.execute('insert into tuning(at,data) values(?,?)', (int(time.time()), raw)); return self.tuning(c)

    def api_admin_undo(self, c, d, ip):
        self.admin(d)
        if not c.execute('delete from tuning where id=(select max(id) from tuning)').rowcount: raise Bad('Non c\'è niente da annullare: valgono già i valori originali.')
        return self.tuning(c)

    def accepted(self, d):
        """Quando ha accettato i termini. Le versioni prima della 2.27 non lo chiedono: resta 0."""
        return int(time.time()) if d.get('accept') is True else 0

    def api_register(self, c, d, ip):
        name, mail, pw = username(d), email(d), password(d)
        self.limit.hit('try' + ip, 100, 3600); self.decent(c, 'Il nome', name)
        if c.execute('select 1 from users where username=?', (name,)).fetchone(): raise Bad('Questo nome utente è già preso.')
        if c.execute('select 1 from users where email=?', (mail,)).fetchone(): raise Bad('C\'è già un account con questa email: entra o recupera la password.')
        self.limit.hit('reg' + ip, 40, 3600)   # largo: molti giocatori possono avere lo stesso indirizzo (Wi-Fi, rete del telefono)
        try: uid = c.execute('insert into users(username,email,pw,name,created,accepted) values(?,?,?,?,?,?)', (name, mail, hash_pw(pw), name, int(time.time()), self.accepted(d))).lastrowid
        except sqlite3.IntegrityError: raise Bad('Nome utente o email già usati.')
        out = self.login_as(c, uid)
        self.send_code(c, {'id': uid, 'username': name}, 'verify', mail)
        return out

    def api_login(self, c, d, ip):
        who, pw = text(d, 'who', 120), d.get('password')
        if not isinstance(pw, str) or len(pw) > 200: raise Bad('Richiesta non valida.')
        self.limit.hit('ip' + ip, 100, 600); self.limit.hit('who' + who.lower(), 10, 600)
        u = c.execute('select * from users where username=? or email=?', (who, who)).fetchone()
        if not check_pw(pw, u['pw'] if u else NOBODY) or not u: raise Bad('Nome utente o password sbagliati.')
        self.limit.clear('who' + who.lower())
        return self.login_as(c, u['id'])

    def api_forgot(self, c, d, ip):
        mail = email(d); self.limit.hit('mail' + ip, 30, 3600); self.limit.hit('mail' + mail.lower(), 3, 3600)
        u = c.execute('select * from users where email=?', (mail,)).fetchone()
        if u: self.send_code(c, u, 'reset', u['email'])
        return {'text': 'Se c\'è un account con questa email, tra poco arriva un codice.'}

    def api_reset(self, c, d, ip):
        self.limit.hit('reset' + ip, 60, 3600); pw = password(d)
        u = c.execute('select * from users where email=?', (email(d),)).fetchone()
        if not u: raise Bad('Codice scaduto: chiedine un altro.')
        self.use_code(c, u['id'], 'reset', d)
        c.execute('update users set pw=?, verified=1 where id=?', (hash_pw(pw), u['id']))
        c.execute('delete from sessions where user=?', (u['id'],))   # fuori tutti, anche chi aveva la password vecchia
        self.limit.clear('who' + u['username'].lower()); self.limit.clear('who' + u['email'].lower())
        return self.login_as(c, u['id'])

    def api_me(self, c, d, u): return {'me': self.me(c, u['id'])}
    def api_logout(self, c, d, u):
        c.execute('delete from sessions where hash=?', (digest(d['token']),)); return {}

    def api_verify(self, c, d, u):
        mail = self.use_code(c, u['id'], 'verify', d)
        try: c.execute('update users set verified=1, email=? where id=?', (mail, u['id']))
        except sqlite3.IntegrityError: raise Bad('Questa email è già usata da un altro account.')
        return {'me': self.me(c, u['id'])}

    def api_resend(self, c, d, u):
        self.limit.hit(f"mailu{u['id']}", 4, 3600); self.send_code(c, u, 'verify', u['email']); return {'text': 'Codice inviato.'}

    def api_update(self, c, d, u):
        name = text(d, 'name', 16) or u['username']; shown = d.get('shown', [])
        if not isinstance(shown, list): raise Bad('Richiesta non valida.')
        self.decent(c, 'Il nome', name)
        for what, k in (('La descrizione', ('bio', 400, True)), ('La città', ('place', 60)), ('La carta preferita', ('favorite', 60))): self.decent(c, what, text(d, *k))
        c.execute('update users set name=?, bio=?, place=?, favorite=?, shown=? where id=?', (name, text(d, 'bio', 400, True), text(d, 'place', 60),
            text(d, 'favorite', 60), json.dumps([k for k in PUBLIC if k in shown]), u['id']))
        return {'me': self.me(c, u['id'])}

    def api_avatar(self, c, d, u):
        """L'immagine e' l'illustrazione di una carta: qui arriva solo il suo numero, vuoto per toglierla."""
        v = text(d, 'avatar', 20)
        if v and not re.fullmatch('[0-9]{2}_[A-Z]{3,8}', v): raise Bad('Immagine non valida.')
        c.execute('update users set avatar=? where id=?', (v, u['id'])); return {'me': self.me(c, u['id'])}

    def confirm(self, d, u):
        self.limit.hit(f"pw{u['id']}", 8, 600)
        if not u['pw']:   # entra solo con Google: al posto della password vale un accesso appena fatto
            if u['entered'] < time.time() - 900: raise Bad('Per sicurezza esci, rientra con Google e riprova entro 15 minuti.')
            return
        if not isinstance(d.get('old'), str) or not check_pw(d['old'][:200], u['pw']): raise Bad('La password attuale è sbagliata.')

    def api_password(self, c, d, u):
        pw = password(d); self.confirm(d, u)
        c.execute('update users set pw=? where id=?', (hash_pw(pw), u['id']))
        c.execute('delete from sessions where user=? and hash<>?', (u['id'], digest(d['token'])))
        return {'text': 'Password cambiata. Gli altri dispositivi dovranno entrare di nuovo.'}

    def api_email(self, c, d, u):
        """L'email nuova vale solo dopo il codice: un errore di battitura non fa perdere l'account."""
        mail = email(d); self.confirm(d, u); self.limit.hit(f"mailu{u['id']}", 4, 3600)
        r = c.execute('select id from users where email=?', (mail,)).fetchone()
        if r and r['id'] != u['id']: raise Bad('Questa email è già usata da un altro account.')
        self.send_code(c, u, 'verify', mail); return {'text': 'Ti ho mandato un codice alla nuova email.'}

    def api_decks(self, c, d, u): return {'decks': json.loads(u['decks'])}
    def api_save_decks(self, c, d, u):
        decks = d.get('decks')
        if not isinstance(decks, dict) or len(decks) > 200 or not all(isinstance(k, str) and len(k) <= 60 and isinstance(v, list) and len(v) <= 200
                and all(isinstance(x, str) and len(x) <= 20 for x in v) for k, v in decks.items()): raise Bad('Mazzi non validi.')
        decks = words.veil_names(decks, self.rx(c))   # il gioco riprende i nomi coperti al prossimo controllo
        c.execute('update users set decks=? where id=?', (json.dumps(decks, ensure_ascii=False), u['id'])); return {'text': f'Mazzi salvati: {len(decks)}.'}

    # ---- Storia: un salvataggio per giocatore, e un solo dispositivo alla volta puo' scriverlo.
    # Chi la apre riceve una chiave; aprirla altrove ne crea un'altra, e quella di prima non vale piu'.
    def api_story_open(self, c, d, u):
        dev, label, now = text(d, 'device', 40), text(d, 'label', 40), int(time.time())
        c.execute('insert or ignore into stories(user) values(?)', (u['id'],))
        r = c.execute('select * from stories where user=?', (u['id'],)).fetchone()
        live = bool(r['owner']) and r['seen'] > now - STORY_LIVE_S
        if live and r['device'] != dev and d.get('take') is not True: return {'busy': True, 'label': r['label']}
        key = secrets.token_urlsafe(16)
        c.execute('update stories set owner=?, device=?, label=?, seen=?, forced=? where user=?', (digest(key), dev, label, now, int(live), u['id']))
        return {'lease': key, 'rev': r['rev'], 'data': json.loads(r['data']) if r['data'] else None, 'mine': r['writer'] == dev}

    def story_lost(self, c, uid):
        """forced: chi ha preso il posto ha visto l'avviso, quindi vale il suo salvataggio."""
        r = c.execute('select label, forced, owner from stories where user=?', (uid,)).fetchone()
        return {'lost': True, 'label': r['label'] if r and r['owner'] else '', 'forced': bool(r and r['forced'])}

    def api_story_save(self, c, d, u):
        self.limit.hit(f"story{u['id']}", 900, 600); data = d.get('data')
        if not isinstance(data, dict): raise Bad('Storia non valida.')
        raw = json.dumps(data, ensure_ascii=False)
        if len(raw) > MAX_STORY: raise Bad('Storia non valida.')
        n = c.execute('update stories set data=?, rev=rev+1, writer=device, seen=? where user=? and owner=?', (raw, int(time.time()), u['id'], digest(text(d, 'lease', 60)))).rowcount
        if not n: return self.story_lost(c, u['id'])
        self.award(c, u['id'], data)
        return {'rev': c.execute('select rev from stories where user=?', (u['id'],)).fetchone()['rev']}

    def api_story_ping(self, c, d, u):
        n = c.execute('update stories set seen=? where user=? and owner=?', (int(time.time()), u['id'], digest(text(d, 'lease', 60)))).rowcount
        return {} if n else self.story_lost(c, u['id'])

    def api_story_close(self, c, d, u):
        c.execute("update stories set owner='' where user=? and owner=?", (u['id'], digest(text(d, 'lease', 60)))); return {}

    def api_matches(self, c, d, u): return {'matches': self.matches(c, u['id'], 50)}

    def api_profile(self, c, d, u):
        r = c.execute('select * from users where username=?', (text(d, 'username', 16),)).fetchone()
        if not r: raise Bad('Giocatore non trovato.')
        return {'profile': self.profile_of(c, r)}

    def profile_of(self, c, r, full=False):
        """Il profilo di un giocatore per gli altri. "full", per l'amministratore: anche cio' che ha nascosto, con l'elenco in "hidden"."""
        show, rx = PUBLIC if full else json.loads(r['shown']), self.rx(c); out = {'username': r['username'], 'name': words.veil(r['name'], rx), 'created': r['created'], 'avatar': r['avatar'], 'awards': json.loads(r['awards']), 'ladder': self.ladder_badge(c, r['id']),
            'face': self.badge(r['badge'], json.loads(r['awards']), self.ladder_points(c, r['id']))}
        if out['ladder'] and not full: del out['ladder']['tokens']   # Token, Frammenti e carte non si raccontano agli altri
        for k in ('bio', 'place', 'favorite'):
            if k in show: out[k] = words.veil(r[k], rx)
        if 'stats' in show: out['stats'] = self.stats(c, r['id'])
        if 'matches' in show: out['matches'] = [{k: m[k] for k in ('at', 'result', 'foe_name', 'turns')} for m in self.matches(c, r['id'], 10)]
        if full: out['hidden'] = [k for k in PUBLIC if k not in json.loads(r['shown'])]
        return out

    def api_export(self, c, d, u):
        return {'dump': {'formato': 'treasure-rush-account-1', 'esportato': int(time.time()), 'profilo': self.me(c, u['id']),
            'mazzi': json.loads(u['decks']), 'storia': next((json.loads(r['data']) for r in c.execute("select data from stories where user=? and data<>''", (u['id'],))), None), 'partite': self.matches(c, u['id'], -1), 'scalata': self.ladder_dump(c, u['id']), 'contro_il_computer': self.solo_dump(c, u['id']),
            'accessi': [dict(r) for r in c.execute('select created, seen, until>0 amministratore from sessions where user=?', (u['id'],))]}}

    def api_delete(self, c, d, u):
        self.confirm(d, u); c.execute('delete from users where id=?', (u['id'],)); return {'text': 'Account eliminato.'}

    def api_ticket(self, c, d, u):
        """Biglietto usa e getta: il server di gioco riceve questo, mai la chiave di accesso."""
        t = secrets.token_urlsafe(24); now = time.time()
        with self.lock:
            self.tickets = {k: v for k, v in self.tickets.items() if v[1] > now}
            self.tickets[digest(t)] = (u['id'], now + TICKET_S)
        return {'ticket': t}

    # ---- richieste del server di gioco
    def internal_ticket(self, c, d):
        with self.lock: v = self.tickets.pop(digest(text(d, 'ticket', 100)), None)
        u = c.execute('select id, username, name, avatar, awards, badge from users where id=?', (v[0],)).fetchone() if v and v[1] > time.time() else None
        if not u: raise Bad('Accesso non valido: entra di nuovo nel tuo account.')
        have = list(json.loads(u['awards']))
        return dict(u) | {'name': words.veil(u['name'], self.rx(c)), 'awards': have} | self.badge(u['badge'], have, self.ladder_points(c, u['id'])) | {'free_min': self.ladder_now(c)[0]['free_min']}

    def internal_match(self, c, d):
        ids = [d['p0'], d['p1']]
        if not all(isinstance(d[k], int) for k in ('p0', 'p1', 'winner', 'turns', 'secs')) or d['winner'] not in (-1, 0, 1): raise Bad('Partita non valida.')
        ids = [i if c.execute('select 1 from users where id=?', (i,)).fetchone() else None for i in ids]
        c.execute('insert into matches(at,p0,p1,winner,turns,secs,reason,rules) values(?,?,?,?,?,?,?,?)', (int(time.time()), *ids, d['winner'], d['turns'], d['secs'], text(d, 'reason', 20), json.dumps(d.get('rules', {}))))
        return {}

    def run(self, path, d, ip, key):
        c = self.db()
        try:
            part = path.strip('/').split('/')
            if len(part) != 2 or not re.fullmatch('[a-z_]+', part[1]): raise Bad('Non trovato.', 404)
            fn = getattr(self, f'{part[0]}_{part[1]}', None) if part[0] in ('api', 'internal') else None
            if fn is None: raise Bad('Non trovato.', 404)
            if part[0] == 'internal':
                if not self.key or not hmac.compare_digest(key.encode(), self.key.encode()): raise Bad('Non trovato.', 404)
                out = fn(c, d)
            elif part[1] in self.OPEN: out = fn(c, d, ip)
            else:
                u = self.user(c, text(d, 'token', 100))
                if u['acting'] and part[1] in PERSONAL: raise Bad('Stai impersonando questo giocatore: password, email e dati personali può cambiarli solo lui.', 403)
                out = fn(c, d, u); news = self.news(c, u['id'])
                if news: out = out | {'news': news}
            c.commit(); return 200, out
        except Bad as e: c.rollback(); return e.code, {'error': str(e)}
        finally: c.close()


def handler(app, origins):
    class H(BaseHTTPRequestHandler):
        timeout = 15
        def log_message(self, *a): pass      # niente indirizzi IP nei registri: quelli degli ospiti stanno in people.py, a scadenza
        def reply(self, code, out):
            raw = json.dumps(out, ensure_ascii=False).encode()
            self.send_response(code); self.send_header('Content-Type', 'application/json; charset=utf-8'); self.send_header('Content-Length', str(len(raw)))
            self.send_header('Cache-Control', 'no-store'); self.send_header('X-Content-Type-Options', 'nosniff')
            if self.headers.get('Origin') in origins:
                self.send_header('Access-Control-Allow-Origin', self.headers['Origin']); self.send_header('Vary', 'Origin')
                self.send_header('Access-Control-Allow-Headers', 'Content-Type')
            self.end_headers(); self.wfile.write(raw)
        def page(self, form=None):
            """Le pagine dell'accesso con Google, aperte nel browser."""
            u = urllib.parse.urlsplit(self.path)
            if u.path not in (('/api/google_yes',) if form is not None else ('/api/google_go', '/api/google')): return self.reply(404, {'error': 'Non trovato.'})
            q = dict(urllib.parse.parse_qsl(u.query if form is None else form))
            cookie = next((x.strip().partition('=')[2] for x in self.headers.get('Cookie', '').split(';') if x.strip().startswith(gauth.COOKIE + '=')), '')
            try: code, head, text = app.google_page(u.path, q, cookie, self.headers.get('X-Real-IP') or self.client_address[0])
            except Exception: traceback.print_exc(); code, head, text = app.google_say(500, '<p>Errore del server: riprova tra poco.</p>')
            raw = text.encode(); self.send_response(code)
            for k, v in head + [('Content-Type', 'text/html; charset=utf-8'), ('Content-Length', str(len(raw))), ('Cache-Control', 'no-store'), ('Referrer-Policy', 'no-referrer'),
                ('X-Content-Type-Options', 'nosniff'), ('Content-Security-Policy', "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'")]: self.send_header(k, v)
            self.end_headers(); self.wfile.write(raw)
        def do_GET(self): self.page()
        def do_OPTIONS(self): self.reply(200, {})
        def do_POST(self):
            try:
                n = int(self.headers.get('Content-Length') or 0)
                if not 0 <= n <= MAX_BODY: self.close_connection = True; return self.reply(413, {'error': 'Richiesta troppo grande.'})
                if self.path == '/api/google_yes': return self.page(self.rfile.read(min(n, 2000)).decode('ascii', 'replace'))
                d = json.loads(self.rfile.read(n) or b'{}')
                if not isinstance(d, dict): raise ValueError
            except ValueError: return self.reply(400, {'error': 'Richiesta non valida.'})
            try: self.reply(*app.run(self.path, d, self.headers.get('X-Real-IP') or self.client_address[0], self.headers.get('X-Key', '')))
            except Exception: traceback.print_exc(); self.reply(500, {'error': 'Errore del server: riprova tra poco.'})
    return H


if __name__ == '__main__':
    a = argparse.ArgumentParser(); a.add_argument('--port', type=int, default=8788); a.add_argument('--db', default='account.db'); a.add_argument('--mail-dir')
    a = a.parse_args()
    srv = ThreadingHTTPServer(('127.0.0.1', a.port), handler(App(a.db, a.mail_dir), os.environ.get('WEB_ORIGIN', '').split())); srv.daemon_threads = True
    print('Account in ascolto su', a.port, flush=True); srv.serve_forever()
