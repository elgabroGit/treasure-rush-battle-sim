"""Accesso con Google (OAuth 2.0, permessi "openid email"). Parla con Google solo questo server; il gioco aspetta.

  gioco    inventa una chiave, apre nel browser /api/google_go?k=<impronta della chiave> e chiede google_poll(chiave)
  browser  /api/google_go -> Google -> /api/google -> "Sei tu? Il gioco mostra il codice 1234" -> /api/google_yes
  gioco    google_poll risponde con l'accesso, oppure "new": manca solo il nome utente (google_register)

La conferma col codice serve perche' chi manda ad altri il proprio link non entri nel loro account. Il segreto sta solo
in GOOGLE_SECRET, sulla VPS: lo mette "sudo treasure-google". Senza, il tasto nel gioco non compare.
account/server.py aggiunge queste richieste alle sue."""
import base64, hashlib, hmac, html, json, os, re, secrets, sqlite3, threading, time, urllib.error, urllib.parse, urllib.request

ID = '585372889551-f8qpmlphdtil2r61pmcjbn4kccqjpcub.apps.googleusercontent.com'   # pubblico: si vede nell'indirizzo
LAST = 600                       # secondi per completare l'accesso
MANY = 5000                      # accessi a meta' tenuti in memoria
COOKIE = 'tr_google'

def digest(s): return hashlib.sha256(s.encode()).hexdigest()
def pin(k): return f'{int(k[:12], 16) % 10000:04d}'   # il codice mostrato dal gioco e dalla pagina: net/account.gd fa lo stesso conto

PAGE = """<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Treasure Rush</title>
<style>body{background:#02040f;color:#dfe8ff;font:19px/1.6 sans-serif;max-width:560px;margin:auto;padding:48px 20px;text-align:center}h1{color:#ffc64d}b{color:#fff}
.pin{font-size:52px;letter-spacing:10px;color:#ffc64d}button{font:inherit;padding:14px 28px;margin:8px;border-radius:10px;border:2px solid #ffc64d;background:#2e2410;color:#ffe9b0;cursor:pointer}
button.no{border-color:#5577aa;background:#0b0f24;color:#dfe8ff}</style></head><body><h1>Treasure Rush</h1>%s</body></html>"""


class Google:
    """Si unisce ad App di account/server.py."""

    def google_setup(self):
        self.g_secret = os.environ.get('GOOGLE_SECRET', '')
        # Gli indirizzi si cambiano solo nelle prove, con un finto Google sul PC
        self.g_auth = os.environ.get('GOOGLE_AUTH', 'https://accounts.google.com/o/oauth2/v2/auth')
        self.g_token = os.environ.get('GOOGLE_TOKEN', 'https://oauth2.googleapis.com/token')
        self.g_back = os.environ.get('GOOGLE_BACK', 'https://treasurerushgame.elgabroweb.it/api/google')
        self.g_lock, self.g_keys, self.g_states = threading.Lock(), {}, {}

    def api_ways(self, c, d, ip): return {'google': bool(self.g_secret)}

    # ---- le pagine aperte nel browser: rispondono (codice, intestazioni, testo)
    def google_say(self, code, text, head=()): return code, list(head), PAGE % text

    def google_page(self, path, q, cookie, ip):
        try:
            if not self.g_secret: raise self.Bad('L\'accesso con Google non è ancora attivo.')
            return {'/api/google_go': self.google_go, '/api/google': self.google_back, '/api/google_yes': self.google_yes}[path](q, cookie, ip)
        except self.Bad as e: return self.google_say(e.code, f'<p>{html.escape(str(e))}</p><p>Torna nel gioco e riprova.</p>')

    def google_go(self, q, cookie, ip):
        self.limit.hit('google' + ip, 60, 600); k = q.get('k', '')
        if not re.fullmatch('[0-9a-f]{64}', k): raise self.Bad('Indirizzo non valido.')
        state, mine, now = secrets.token_urlsafe(32), secrets.token_urlsafe(32), time.time()
        e = {'k': k, 'state': digest(state), 'browser': digest(mine), 'nonce': secrets.token_urlsafe(24), 'verifier': secrets.token_urlsafe(48), 'until': now + LAST, 'step': 'go'}
        with self.g_lock:
            for x in [x for x in self.g_keys.values() if x['until'] < now]: self.google_drop(x)
            old = self.g_keys.get(k)
            if old and old['step'] != 'go': raise self.Bad('Questo accesso è già in corso.')
            if old: self.google_drop(old)
            if len(self.g_keys) >= MANY: raise self.Bad('Troppi accessi insieme: riprova tra poco.', 503)
            self.g_keys[k] = self.g_states[e['state']] = e
        sha = base64.urlsafe_b64encode(hashlib.sha256(e['verifier'].encode()).digest()).rstrip(b'=').decode()
        to = self.g_auth + '?' + urllib.parse.urlencode({'client_id': ID, 'redirect_uri': self.g_back, 'response_type': 'code', 'scope': 'openid email',
            'state': state, 'nonce': e['nonce'], 'code_challenge': sha, 'code_challenge_method': 'S256', 'prompt': 'select_account'})
        return 302, [('Location', to), ('Set-Cookie', f'{COOKIE}={mine}; Path=/api/; Max-Age={LAST}; Secure; HttpOnly; SameSite=Lax')], ''

    def google_drop(self, e):   # con g_lock gia' preso
        self.g_keys.pop(e['k'], None); self.g_states.pop(e['state'], None)

    def google_mine(self, q, cookie, step, then):
        """L'accesso a cui si riferisce la pagina, solo nel browser che l'ha cominciato e una volta sola per passaggio."""
        with self.g_lock:
            e = self.g_states.get(digest(q.get('state', '')))
            if not e or e['until'] < time.time() or e['step'] != step or not hmac.compare_digest(e['browser'], digest(cookie)): raise self.Bad('Accesso scaduto o già usato.')
            e['step'] = then; return e

    def google_back(self, q, cookie, ip):
        e = self.google_mine(q, cookie, 'go', 'busy')
        try:
            if 'code' not in q: raise self.Bad('Accesso con Google annullato.')
            e['sub'], e['email'] = self.google_who(q['code'], e)
        except self.Bad as x: e['error'] = str(x); e['step'] = 'error'; raise
        e['step'] = 'ask'
        return self.google_say(200, f"""<p>Entri come <b>{html.escape(e['email'])}</b>.</p><p>Il gioco mostra questo codice?</p><p class="pin">{pin(e['k'])}</p>
<form method="post" action="/api/google_yes"><input type="hidden" name="state" value="{html.escape(q['state'])}"><button name="ok" value="1">Sì, entra</button><button class="no" name="ok" value="0">No, annulla</button></form>
<p>Se non hai aperto tu Treasure Rush, o il codice è diverso, annulla.</p>""")

    def google_yes(self, q, cookie, ip):
        yes = q.get('ok') == '1'; e = self.google_mine(q, cookie, 'ask', 'yes' if yes else 'error')
        if not yes:
            e['error'] = 'Accesso con Google annullato.'; return self.google_say(200, '<p>Annullato: nessuno è entrato.</p>')
        return self.google_say(200, '<p><b>Fatto!</b></p><p>Chiudi questa pagina e torna nel gioco.</p>')

    def google_who(self, code, e):
        """Scambia il codice con l'identita'. Il gettone arriva direttamente da Google su HTTPS, quindi la firma non serve."""
        data = urllib.parse.urlencode({'code': code, 'client_id': ID, 'client_secret': self.g_secret, 'redirect_uri': self.g_back,
            'grant_type': 'authorization_code', 'code_verifier': e['verifier']}).encode()
        try:
            with urllib.request.urlopen(urllib.request.Request(self.g_token, data), timeout=12) as r: t = json.loads(r.read(100_000))['id_token'].split('.')[1]
            t = json.loads(base64.urlsafe_b64decode(t + '=' * (-len(t) % 4)))
        except urllib.error.HTTPError as x:   # solo il tipo di errore, mai codici o indirizzi
            try: why = str(json.loads(x.read(2000)).get('error', ''))[:40]
            except ValueError: why = ''
            print('Google ha rifiutato:', x.code, why, flush=True); raise self.Bad('Google non ha confermato l\'accesso.')
        except (OSError, ValueError, KeyError, IndexError) as x:
            print('Google non risponde:', type(x).__name__, flush=True); raise self.Bad('Google non risponde: riprova tra poco.')
        good = t.get('iss') in ('https://accounts.google.com', 'accounts.google.com') and t.get('aud') == ID and t.get('nonce') == e['nonce'] \
            and isinstance(t.get('exp'), (int, float)) and t['exp'] > time.time() and isinstance(t.get('sub'), str) and t['sub'] and isinstance(t.get('email'), str)
        if not good: raise self.Bad('Google non ha confermato l\'accesso.')
        if t.get('email_verified') is not True: raise self.Bad('L\'email di questo account Google non è confermata.')
        return t['sub'], t['email'][:120]

    # ---- il gioco
    def google_entry(self, d):
        key = d.get('key')
        if not isinstance(key, str) or not 32 <= len(key) <= 100: raise self.Bad('Richiesta non valida.')
        with self.g_lock:
            e = self.g_keys.get(digest(key))
            if e and e['until'] < time.time(): self.google_drop(e); e = None
            if e and e['step'] == 'error': self.google_drop(e); raise self.Bad(e['error'])
        return e

    def google_done(self, e):
        with self.g_lock: self.google_drop(e)

    def google_known(self, c, e):
        """L'account di questa persona, o None se e' nuova. Si collega per email solo se e' confermata da Google e nel gioco."""
        u = c.execute("select * from users where google=?", (e['sub'],)).fetchone()
        if u: return u
        u = c.execute('select * from users where email=?', (e['email'],)).fetchone()
        if not u: return None
        if u['google']: self.google_done(e); raise self.Bad('L\'account con questa email è già collegato a un altro account Google.')
        if not u['verified']:
            self.google_done(e); raise self.Bad('C\'è già un account con questa email, ma non è confermata. Entra con la password, conferma l\'email dal profilo e poi riprova con Google.')
        c.execute('update users set google=? where id=?', (e['sub'], u['id'])); return u

    def api_google_poll(self, c, d, ip):
        self.limit.hit('poll' + ip, 3000, 600); e = self.google_entry(d)
        if not e or e['step'] != 'yes': return {'wait': True}
        u = self.google_known(c, e)
        if not u: return {'new': True, 'email': e['email']}
        out = self.login_as(c, u['id']); self.google_done(e); return out

    def api_google_register(self, c, d, ip):
        name = self.username(d); self.limit.hit('try' + ip, 100, 3600); e = self.google_entry(d)
        if not e or e['step'] != 'yes': raise self.Bad('Tempo scaduto: riprova con Google.')
        self.decent(c, 'Il nome', name)
        if d.get('accept') is not True: raise self.Bad('Per creare l\'account devi accettare i termini di servizio.')
        if c.execute('select 1 from users where username=?', (name,)).fetchone(): raise self.Bad('Questo nome utente è già preso.')
        if self.google_known(c, e): raise self.Bad('Hai già un account: entra con Google.')
        self.limit.hit('reg' + ip, 40, 3600)
        try: uid = c.execute("insert into users(username,email,pw,name,verified,google,created,accepted) values(?,?,'',?,1,?,?,?)", (name, e['email'], name, e['sub'], int(time.time()), self.accepted(d))).lastrowid
        except sqlite3.IntegrityError: raise self.Bad('Nome utente o email già usati.')
        out = self.login_as(c, uid); self.google_done(e); return out
