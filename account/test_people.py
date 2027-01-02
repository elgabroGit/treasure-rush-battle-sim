"""Prove di utenti, ospiti e storico per l'amministratore:  python account/test_people.py"""
import os, sys, tempfile, time
sys.path.insert(0, os.path.dirname(__file__)); os.environ['INTERNAL_KEY'] = 'k'
import server, people
bad = 0
def ok(x, what):
    global bad; bad += not x; print('OK      ' if x else 'FALLITO ', what)
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as D:
    app = server.App(D + '/a.db', D + '/mail'); app.admin_hash = server.hash_pw('segretissima')
    def go(p, ip='1.1.1.1', key='', **d): return app.run(p, d, ip, key)
    reg = lambda n: go('/api/register', username=n, email=n + '@x.it', password='password1')[1]['token']
    T, T2 = reg('Mario'), reg('Luigi'); A = go('/api/admin_login', password='segretissima')[1]['admin']
    P = lambda: go('/api/admin_people', admin=A)[1]
    G = lambda **d: go('/api/admin_games', admin=A, **d)[1]
    game = dict(mode='Storia', foe='Il Corsaro', winner=0, turns=7, secs=300)
    for what in ('people', 'games'): ok([go('/api/admin_' + what, **x)[0] for x in ({}, {'admin': T}, {'token': T})] == [403] * 3, f'{what}: solo l\'amministratore')
    go('/api/tuning', ip='5.5.5.5'); go('/api/tuning', ip='5.5.5.5'); go('/api/tuning', ip='6.6.6.6', token=T)
    ok([g['ip'] for g in P()['guests']] == ['5.5.5.5'], 'chi apre il gioco senza account si vede una volta; di chi ha un account l\'IP non si salva')
    ok(go('/api/tuning', ip='7.7.7.7', token='scaduto')[0] == 200, 'un accesso scaduto non ferma il gioco')
    ok(go('/api/played', ip='5.5.5.5', **game)[0] == 200 and go('/api/played', ip='6.6.6.6', token=T, **(game | {'winner': 1.0}))[0] == 200, 'partite contro il computer')
    wrong = [{'mode': 'Altro'}, {'winner': 2}, {'winner': True}, {'turns': 'x'}, {'secs': None}, {'foe': 5}, {'turns': 1e99}]
    ok(all(go('/api/played', **(game | w))[0] == 400 for w in wrong), 'partite strane rifiutate')
    go('/internal/match', key='k', p0=1, p1=2, winner=1, turns=9, secs=500, reason='segnalino', rules={})
    with app.db() as c: c.execute("insert into ladder_log(user,game,at,foe,foe_points,bot,result,points,tokens) values(1,'g',1,'LupoTV',0,1,-1,-10,-2),(1,'h',1,'Luigi',0,0,1,25,4)")
    c.close()
    p = P(); u = {x['username']: x for x in p['users']}
    ok((u['Mario']['online'], u['Mario']['won'], u['Mario']['solo'], u['Luigi']['won']) == (1, 0, 2, 1) and p['games'] == 4, 'conti degli utenti, senza partite doppie')
    ok(p['guests'][1]['won'] == 1 and p['guests'][1]['solo'] == 1 if p['guests'][1]['ip'] == '5.5.5.5' else p['guests'][0]['won'] == 1, 'conti degli ospiti')
    ok('pw' not in str(p) and 'password' not in str(p), 'niente impronte delle password')
    ok(len(G()['games']) == 4 and len(G(user=1)['games']) == 3 and len(G(user=2.0)['games']) == 1 and [x['ip'] for x in G(guest='5.5.5.5')['games']] == ['5.5.5.5'], 'storico di tutti, di uno, di un ospite')
    ok(next(x for x in G()['games'] if x['mode'] == 'Scalata, bot')['winner'] == 1, 'sconfitta contro un bot')
    ok(G(guest="x' or 1=1 --")['games'] == [] and G(skip='a')['more'] is False, 'richieste strane')
    for i in range(65): go('/api/played', ip='8.8.8.8', **game)
    a, b = G(guest='8.8.8.8'), G(guest='8.8.8.8', skip=60); ok((len(a['games']), a['more'], len(b['games']), b['more']) == (60, True, 5, False), 'a pagine')
    ok([go('/api/played', ip='8.8.8.8', **game)[0] for _ in range(140)][-1] == 429, 'limite per indirizzo')
    with app.db() as c: c.execute('update guests set last=last-? where ip=?', (people.KEEP + 9, '5.5.5.5')); c.execute('update solo set at=at-? where ip=? or user=1', (people.KEEP + 9, '5.5.5.5'))
    c.close(); go('/api/tuning', ip='9.9.9.9')
    ok('5.5.5.5' not in str(P()) and G(guest='5.5.5.5')['games'] == [] and len(G(user=1)['games']) == 3, 'dopo 90 giorni gli IP spariscono, le partite degli utenti no')
    # Chi c'e' adesso
    L = lambda: go('/api/admin_live', admin=A)[1]; al = lambda i, w='Menu', **d: go('/api/alive', id=i * 8, where=w, **d)[0]
    ok([go('/api/admin_live', **x)[0] for x in ({}, {'admin': T})] == [403] * 2 and L()['online'] == 0 and not L()['known'], 'online adesso: solo l\'amministratore, all\'inizio nessuno')
    al('a', 'Storia'); al('a', 'Storia'); al('b', 'Storia'); al('c', 'x'); al('d', 'Duello Libero', token=T); al('e', 'Menu', token=T); l = L()
    ok(l['guests'] == {'Storia': 2, 'Menu': 1} and l['users'] == [{'id': 1, 'username': 'Mario', 'where': 'Menu'}] and l['online'] == 4, f'ospiti e utenti, due dispositivi contano uno {l}')
    al('a', 'Scalata', token=T2); ok(L()['guests'] == {'Storia': 1, 'Menu': 1} and len(L()['users']) == 2, 'un ospite che entra non si conta due volte')
    lv = lambda **d: go('/internal/live', key='k', **({'seek': [], 'tables': [], 'lobby': 0} | d))[0]; ok(go('/internal/live', key='x')[0] == 404 or go('/internal/live', key='x')[0] == 403, 'Scalata e stanze le dice solo il server di gioco')
    lv(seek=[1], lobby=3, tables=[{'ladder': True, 'playing': True, 'bot': True, 'users': [2]}, {'ladder': False, 'playing': True, 'bot': False, 'users': [77, 78]}, {'ladder': False, 'playing': False, 'bot': False, 'users': []}]); l = L()
    ok((l['seeking'], l['ranked'], l['ranked_bots'], l['rooms'], l['waiting'], l['lobby']) == (1, 1, 1, 2, 1, 3) and [u['where'] for u in l['users']] == ['Scalata: contro un BOT', 'Scalata: cerca un avversario'], f'Scalata e stanze {l}')
    a2 = go('/api/admin_act', admin=A, user=2)[1]['as_token']; n = len(app.beats); al('z', token=a2); ok(len(app.beats) == n, 'chi impersona non conta come quel giocatore')
    ok(go('/api/alive', id='x')[0] == 400 and go('/api/alive', id=5)[0] == 400 and go('/api/alive', id='q' * 8, where=[1])[0] == 200, 'richieste strane')
    app.beats = {k: (v[0] - 100, *v[1:]) for k, v in app.beats.items()}; app.tables['at'] -= 100; ok(L()['online'] == 0 and not L()['known'] and L()['ranked'] == 0, 'chi chiude il gioco sparisce')
    ok(len(go('/api/export', token=T)[1]['dump']['contro_il_computer']) == 1, 'nei dati esportati')
    go('/internal/match', key='k', p0=77, p1=78, winner=1, turns=1, secs=1, reason='abbandono', rules={}); ok(all(x['a'] or x['b'] or x['ip'] for x in G()['games']), 'le partite tra account eliminati non si vedono')
    # profilo completo e impersonare
    go('/api/update', token=T, name='Mario', bio='segreto', shown=['stats'])
    for what in ('profile', 'act'): ok([go('/api/admin_' + what, user=1, **x)[0] for x in ({}, {'admin': T}, {'token': T})] == [403] * 3 and go('/api/admin_' + what, admin=A, user=99)[0] == 400 and go('/api/admin_' + what, admin=A)[0] == 400, f'{what}: solo l\'amministratore, e solo chi esiste')
    f = go('/api/admin_profile', admin=A, user=1)[1]['profile']; o = go('/api/profile', token=T2, username='Mario')[1]['profile']
    ok(f['bio'] == 'segreto' and 'bio' in f['hidden'] and f['private']['email'] == 'Mario@x.it' and 'bio' not in o and 'private' not in o and 'hidden' not in o, 'l\'amministratore vede tutto il profilo, gli altri no')
    seen = next(x['seen'] for x in P()['users'] if x['username'] == 'Mario'); r = go('/api/admin_act', admin=A, user=1)[1]; X = r['as_token']
    ok(r['as_me']['username'] == 'Mario' and 'token' not in r and go('/api/me', token=X)[1]['me']['username'] == 'Mario' and go('/api/ticket', token=X)[0] == 200, 'si entra al posto del giocatore')
    ok([go('/api/' + k, token=X, old='password1', password='password2', email='z@x.it', code='1')[0] for k in sorted(server.PERSONAL)] == [403] * 6 and go('/api/me', token=T)[0] == 200, 'password, email e dati personali non si toccano')
    with app.db() as c: c.execute('update sessions set seen=seen+5000 where until>0')
    c.close(); ok(next(x['seen'] for x in P()['users'] if x['username'] == 'Mario') == seen, 'non sembra entrato lui')
    ok(any(x['amministratore'] for x in go('/api/export', token=T)[1]['dump']['accessi']), 'il giocatore lo trova nei suoi dati')
    with app.db() as c: c.execute('update sessions set until=5 where until>0')
    c.close(); ok(go('/api/me', token=X)[0] == 401, 'l\'accesso finisce da solo')
    # copie del database: una a ogni entrata, al massimo cinque
    ok(len(P()['copies']) == 1, 'una copia entrando, nessuna per le altre operazioni')
    go('/api/admin_login', password='sbagliata'); ok(len(P()['copies']) == 1, 'password sbagliata: nessuna copia')
    for i in range(6):
        with app.db() as c: c.execute('update users set place=? where id=2', (str(i),))
        c.close(); go('/api/admin_login', password='segretissima', ip='2.2.2.2')
    def place(i):
        import sqlite3; x = sqlite3.connect(f'{D}/a.db.copia-{i}'); v = x.execute('select place from users where id=2').fetchone()[0]; x.close(); return v
    ok([place(i) for i in range(1, 6)] == ['5', '4', '3', '2', '1'] and len(P()['copies']) == 5 and not os.path.exists(D + '/a.db.copia-6'), 'cinque copie, dalla piu\' recente')
    real = app.path; app.path = D + '/manca/a.db'; app.copy_db(); app.path = real
    ok(app.copy_failed and P()['copy_failed'] and len(P()['copies']) == 5, 'una copia non riuscita si vede, e le altre restano')
    go('/api/delete', token=T, old='password1'); ok('Mario' not in str(P()) and all(x['a'] != 'Mario' for x in G()['games']), 'account eliminato: sparisce')
print('utenti:', 'tutto OK' if not bad else f'{bad} ERRORI'); sys.exit(bad > 0)
