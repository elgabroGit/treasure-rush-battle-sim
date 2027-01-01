"""Prove delle parole vietate e dell'eliminazione dal pannello:  python account/test_words.py"""
import json, os, pathlib, re, sys, tempfile
sys.path.insert(0, os.path.dirname(__file__)); os.environ['INTERNAL_KEY'] = 'k'
import server, words
bad = 0
def ok(x, what):
    global bad; bad += not x; print('OK      ' if x else 'FALLITO ', what)
rx = re.compile(words.pattern(words.BASE)); hit = lambda t: rx.search(t) is not None
for t in ['cazzo', 'CAZZO!', 'che caaazzzo fai', 'c4zz0', 'k a z z o', 'c.a.z.z.o', 'c_a_z_z_o', 'cazzata', 'incazzato', 'm3rda', 'stronz@', 'vaffanculo', 'vai a fare in culo', 'porco dio', 'porcodio', 'PORCO  D10', 'puttanata', 'sh1t', 'fuuuck', 'n1gger', 'figa.']:
    ok(hit(t), 'vietata: ' + t)
for t in ['ciao, bella partita', 'pazzo', 'ragazzo', 'il ragazzo', 'Negroni', 'Montenegro', 'calcolo', 'ridicolo', 'articolo', 'minuto', 'ho 2 minuti', 'dio mio', 'figata', 'fico', 'merenda', 'mercato', 'scusa', 'cane', 'Dionigi', 'bastardo di strada', 'sono in ritardo', 'casa', 'a z', 'Yoshitaka', 'lo so che fa caldo', 'assassino', 'classico', '50 50', 'troiano']:
    ok(not hit(t), 'permessa: ' + t)
C = json.loads((pathlib.Path(server.__file__).parent.parent / 'data/cards.json').read_text(encoding='utf-8'))
wrong = [c['nome'] for c in C.values() if hit(c['nome'] + ' ' + c.get('effetto', ''))]; ok(not wrong, f'nomi e testi delle carte si possono scrivere {wrong}')
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as D:
    app = server.App(D + '/a.db', D + '/mail'); app.admin_hash = server.hash_pw('segretissima')
    def go(p, key='', **d): return app.run(p, d, '1.1.1.1', key)
    reg = lambda n, **k: go('/api/register', username=n, email=n + '@x.it', password='password1', **k)
    ok(all(reg(n)[0] == 400 for n in ('cazzone', 'BellaFiga', 'M3rda99', 'xXstronzoXx', 'figa_2000')), 'nomi utente rifiutati')
    s, r = reg('Mario', accept=True); T = r['token']; ok(s == 200 and reg('Luigi')[0] == 200, 'nomi normali accettati')
    with app.db() as c: a = {x['username']: x['accepted'] for x in c.execute('select username, accepted from users')}
    c.close(); ok(a['Mario'] > 0 and a['Luigi'] == 0, 'si ricorda quando ha accettato i termini')
    up = lambda **d: go('/api/update', token=T, shown=[], **d)
    ok(up(name='Il merdoso')[0] == 400 and up(bio='porco\ndio')[0] == 400 and up(place='Culo')[0] == 400 and up(name='Il Re', bio='Gioco Blu.\nSfidami!')[0] == 200, 'nome e profilo')
    A = go('/api/admin_login', password='segretissima')[1]['admin']; W = lambda **d: go('/api/admin_words', admin=A, **d)
    ok(go('/api/admin_words')[0] == 403 and go('/api/admin_delete', user=1, username='Mario')[0] == 403 and go('/internal/words')[0] == 404, 'solo amministratore e server di gioco')
    ok('luigi' in W(add=' LUIGI ')[1]['words'] and [u['rude'] for u in sorted(go('/api/admin_people', admin=A)[1]['users'], key=lambda u: u['id'])] == [False, True], 'parola aggiunta: chi la usa gia\' viene segnalato')
    ok('culo' not in W(remove='culo')[1]['words'] and up(name='Re', place='Culo')[0] == 200 and 'culo' in W(add='culo')[1]['words'], 'parola di base tolta e rimessa')
    ok('luigi' not in W(remove='luigi')[1]['words'], 'parola aggiunta tolta')
    ok(all(W(add=x)[0] == 400 for x in ('', 'ab', '**', 'a.*b', '(x', 5, None, 'x' * 40, 'a*b')), 'voci non valide')
    ok(re.compile(go('/internal/words', key='k')[1]['chat']).search('cazzo'), 'espressione per la chat')
    dele = lambda **d: go('/api/admin_delete', admin=A, **d)
    ok(dele(user=1, username='Luigi')[0] == 400 and dele(user='1', username='Mario')[0] == 400 and dele(user=1.0, username='Mario')[0] == 200, 'eliminazione: numero e nome devono combaciare')
    ok(go('/api/me', token=T)[0] == 401 and [u['username'] for u in go('/api/admin_people', admin=A)[1]['users']] == ['Luigi'], 'account eliminato e uscito ovunque')
print('parole:', 'tutto OK' if not bad else f'{bad} ERRORI'); sys.exit(bad > 0)
