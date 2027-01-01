"""Prove dell'accesso con Google, con un finto Google:  python account/test_google.py"""
import hashlib, os, secrets, sys, tempfile, threading, time
from http.server import ThreadingHTTPServer
sys.path.insert(0, os.path.dirname(__file__))
import fake_google as fake
F = fake.serve(0); A = f'http://127.0.0.1:{F.server_port}'
os.environ |= {'INTERNAL_KEY': 'k', 'GOOGLE_SECRET': 'segreto', 'GOOGLE_AUTH': A + '/auth', 'GOOGLE_TOKEN': A + '/token'}
import gauth, server
bad = 0
def ok(x, what):
    global bad; bad += not x; print('OK      ' if x else 'FALLITO ', what)
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as D:
    app = server.App(D + '/a.db', D + '/mail'); S = ThreadingHTTPServer(('127.0.0.1', 0), server.handler(app, [])); threading.Thread(target=S.serve_forever, daemon=True).start()
    B = f'http://127.0.0.1:{S.server_port}'; app.g_back = B + '/api/google'
    def go(p, ip='1.1.1.1', **d): return app.run('/api/' + p, d, ip, '')
    def key(): k = secrets.token_hex(32); return k, B + '/api/google_go?k=' + hashlib.sha256(k.encode()).hexdigest()
    def who(**d): fake.WHO.clear(); fake.WHO.update({'email': 'nuovo@gmail.com', 'email_verified': True, 'sub': '1001'} | d)
    def enter(yes='1', **d): who(**d); k, u = key(); page = fake.browse(u, yes); return k, page, go('google_poll', key=k)
    ok(go('ways')[1] == {'google': True}, 'il gioco sa che si puo\' usare')
    k, u = key(); ok(go('google_poll', key=k)[1] == {'wait': True}, 'prima si aspetta')
    k, page, (s, r) = enter()
    ok(gauth.pin(hashlib.sha256(k.encode()).hexdigest()) in page[0] and 'nuovo@gmail.com' in page[0] and 'Fatto' in page[1], 'la pagina chiede conferma con il codice')
    ok(r == {'new': True, 'email': 'nuovo@gmail.com'}, 'persona nuova: manca il nome utente')
    ok(go('google_register', key=k, username='a b', accept=True)[0] == 400 and go('google_register', key='x' * 40, username='Gino', accept=True)[0] == 400 and go('google_register', key=k, username='Gino')[0] == 400, 'nome o chiave sbagliati')
    s, r = go('google_register', key=k, username='Gino', accept=True); T = r.get('token')
    ok(s == 200 and r['me']['verified'] and r['me']['google'] and not r['me']['password'], 'account creato, email gia\' confermata')
    ok(go('google_register', key=k, username='Gino2', accept=True)[0] == 400 and go('google_poll', key=k)[1] == {'wait': True}, 'la chiave vale una volta')
    r = enter(email='cambiata@gmail.com')[2][1]; ok(r.get('me', {}).get('username') == 'Gino', 'chi torna entra subito, anche se su Google ha cambiato email')
    ok(all(go('login', who='Gino', password=p)[0] == 400 for p in ('', 'password1')), 'senza password non si entra con la password')
    # account gia' esistenti
    M = go('register', username='Mario', email='mario@gmail.com', password='password1')[1]['token']
    s, r = enter(email='mario@gmail.com', sub='2002')[2]; ok(s == 400 and 'non è confermata' in r['error'], 'email non confermata nel gioco: non si collega')
    code = open(D + '/mail/mario@gmail.com.txt', encoding='utf-8').read().split('è:')[1].split()[0]; go('verify', token=M, code=code)
    s, r = enter(email='mario@gmail.com', sub='2002', email_verified=False)[2]; ok(s == 400 and 'Google non è confermata' in r['error'], 'email non confermata da Google: non si collega')
    s, r = enter(email='MARIO@gmail.com', sub='2002')[2]; ok(r.get('me', {}).get('username') == 'Mario' and r['me']['google'] and r['me']['password'], 'confermata da tutti e due: collegato, senza doppioni')
    ok(go('login', who='Mario', password='password1')[0] == 200, 'la password vale ancora')
    s, r = enter(email='mario@gmail.com', sub='3003')[2]; ok(s == 400 and 'altro account Google' in r['error'], 'un solo account Google per giocatore')
    with app.db() as c: n = c.execute('select count(*) from users').fetchone()[0]
    c.close(); ok(n == 2, 'nessun doppione')
    k, _, _ = enter(email='x@gmail.com', sub='4'); ok(go('google_register', key=k, username='mario', accept=True)[0] == 400 and go('google_register', key=k, username='Xavier', accept=True)[0] == 200, 'nome preso: se ne sceglie un altro')
    # sicurezza
    ok(enter('0', email='y@gmail.com', sub='5')[2] == (400, {'error': 'Accesso con Google annullato.'}), 'annullato')
    for w in ({'aud': 'altro'}, {'iss': 'https://x.it'}, {'nonce': 'x'}, {'exp': 1}, {'sub': 5}): ok(enter(**({'sub': '6'} | w))[2][0] == 400, f'identita\' falsa rifiutata: {w}')
    who(email='z@gmail.com', sub='7'); k, u = key(); s, h, _ = fake.get(u); ck = h['Set-Cookie']; s, h, _ = fake.get(h['Location'])
    ok('HttpOnly' in ck and 'Secure' in ck and 'SameSite=Lax' in ck, 'cookie protetto')
    ok('scaduto' in fake.get(h['Location'])[2] and 'scaduto' in fake.get(h['Location'], cookie=gauth.COOKIE + '=x')[2], 'un altro browser non puo\' finire l\'accesso')
    s, hh, t = fake.get(h['Location'], cookie=ck.split(';')[0]); ok('z@gmail.com' in t and "default-src 'none'" in hh['Content-Security-Policy'], 'il browser giusto si\'')
    ok('scaduto' in fake.get(h['Location'], cookie=ck.split(';')[0])[2] and go('google_poll', key=k)[1] == {'wait': True}, 'una volta sola, e senza conferma non si entra')
    k, u = key(); fake.get(u); app.g_keys[hashlib.sha256(k.encode()).hexdigest()]['until'] = 1; ok(go('google_poll', key=k)[1] == {'wait': True} and not any(e['until'] == 1 for e in app.g_keys.values()), 'scaduto')
    who(email='<b>@gmail.com', sub='8'); ok('<b>@' not in fake.browse(key()[1])[0], 'testo ripulito nella pagina')
    ok([fake.get(B + p)[0] for p in ('/api/google_go', '/api/google', '/api/google_yes', '/api/me', '/x')] == [400, 400, 404, 404, 404], 'indirizzi sbagliati')
    ok(all(go('google_poll', key=x)[0] == 400 for x in (None, 5, 'corta', 'x' * 500)), 'chiavi strane')
    # chi non ha una password
    with app.db() as c: c.execute('update sessions set created=1 where hash=?', (server.digest(T),))
    c.close(); ok('rientra con Google' in go('delete', token=T)[1]['error'], 'per eliminare serve un accesso recente')
    T = enter()[2][1]['token']; ok(go('password', token=T, password='nuovissima')[0] == 200 and go('login', who='Gino', password='nuovissima')[0] == 200, 'puo\' aggiungere una password')
    ok(go('delete', token=T)[0] == 400 and go('delete', token=T, old='nuovissima')[0] == 200, 'da li\' in poi serve quella')
    raw = open(D + '/a.db', 'rb').read(); ok(b'segreto' not in raw, 'il segreto non finisce nel database')
    app.g_secret = ''; ok(go('ways')[1] == {'google': False} and 'non è ancora attivo' in fake.get(key()[1])[2], 'senza segreto e\' spento')
print('google:', 'tutto OK' if not bad else f'{bad} ERRORI'); sys.exit(bad > 0)
