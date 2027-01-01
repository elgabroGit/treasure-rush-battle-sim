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
    ok(len(go('/api/export', token=T)[1]['dump']['contro_il_computer']) == 1, 'nei dati esportati')
    go('/internal/match', key='k', p0=77, p1=78, winner=1, turns=1, secs=1, reason='abbandono', rules={}); ok(all(x['a'] or x['b'] or x['ip'] for x in G()['games']), 'le partite tra account eliminati non si vedono')
    go('/api/delete', token=T, old='password1'); ok('Mario' not in str(P()) and all(x['a'] != 'Mario' for x in G()['games']), 'account eliminato: sparisce')
print('utenti:', 'tutto OK' if not bad else f'{bad} ERRORI'); sys.exit(bad > 0)
