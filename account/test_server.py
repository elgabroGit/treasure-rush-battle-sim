"""Prove del servizio account:  python account/test_server.py"""
import os, sys, tempfile, time
sys.path.insert(0, os.path.dirname(__file__)); os.environ['INTERNAL_KEY'] = 'k'
import server
bad = 0
def ok(x, what):
    global bad; bad += not x; print('OK      ' if x else 'FALLITO ', what)
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as D:
    app = server.App(D + '/a.db', D + '/mail')
    def go(p, ip='1.1.1.1', key='', **d): return app.run(p, d, ip, key)
    def code(mail): return open(f'{D}/mail/{mail}.txt', encoding='utf-8').read().split('è:')[1].split()[0]
    for d in [dict(username='ab'), dict(username='a b c'), dict(email='boh'), dict(password='corta'), dict(username=5)]:
        ok(go('/api/register', **({'username': 'Mario', 'email': 'm@x.it', 'password': 'password1'} | d))[0] == 400, f'rifiuta {d}')
    s, r = go('/api/register', username='Mario', email='m@x.it', password='password1'); T = r['token']
    ok(s == 200 and r['me']['username'] == 'Mario' and not r['me']['verified'], 'registrazione')
    ok(go('/api/register', username='mario', email='z@x.it', password='password1')[0] == 400, 'nome doppio, maiuscole comprese')
    ok(go('/api/register', username='Altro', email='M@x.it', password='password1')[0] == 400, 'email doppia')
    raw = open(D + '/a.db', 'rb').read() + (open(D + '/a.db-wal', 'rb').read() if os.path.exists(D + '/a.db-wal') else b'')
    ok(b'password1' not in raw and T.encode() not in raw, 'password e accessi non sono mai in chiaro nel database')
    ok(go('/api/login', who='MARIO', password='password1')[0] == 200 and go('/api/login', who='m@x.it', password='password1')[0] == 200, 'accesso con nome o email')
    a, b = go('/api/login', who='Mario', password='sbagliata'), go('/api/login', who='nessuno', password='sbagliata')
    ok(a == b and a[0] == 400, 'stesso errore se manca l\'utente o la password e\' sbagliata')
    ok(go('/api/me', token='x')[0] == 401 and go('/api/me')[0] == 401, 'senza accesso non si vede nulla')
    ok(go('/api/verify', token=T, code='000')[0] == 400 and go('/api/verify', token=T, code=code('m@x.it'))[1]['me']['verified'], 'conferma email')
    ok(go('/api/verify', token=T, code=code('m@x.it'))[0] == 400, 'un codice vale una volta')
    s, r = go('/api/update', token=T, name='Super Mario', bio='Ciao\na tutti', place='Verona', favorite='Judas', shown=['bio', 'email', 'stats'])
    ok(r['me']['name'] == 'Super Mario' and r['me']['shown'] == ['bio', 'stats'], 'profilo modificato, si mostra solo il previsto')
    ok(go('/api/update', token=T, bio='x' * 401)[0] == 400, 'descrizione troppo lunga')
    T2 = go('/api/register', username='Luigi', email='l@x.it', password='password2')[1]['token']
    p = go('/api/profile', token=T2, username='mario')[1]['profile']
    ok(p['bio'] == 'Ciao\na tutti' and 'place' not in p and 'email' not in p, 'agli altri solo cio\' che si e\' scelto')
    tick = go('/api/ticket', token=T)[1]['ticket']
    ok(go('/internal/ticket', ticket=tick)[0] == 404 and go('/internal/ticket', key='no', ticket=tick)[0] == 404, 'la parte interna vuole la chiave')
    s, one = go('/internal/ticket', key='k', ticket=tick); ok(s == 200 and one['name'] == 'Super Mario', 'biglietto valido')
    ok(go('/internal/ticket', key='k', ticket=tick)[0] == 400, 'biglietto usa e getta')
    two = go('/internal/ticket', key='k', ticket=go('/api/ticket', token=T2)[1]['ticket'])[1]
    for w in (0, 0, 1, -1): go('/internal/match', key='k', p0=one['id'], p1=two['id'], winner=w, turns=7, secs=300, reason='fine', rules={'goal': 3})
    ok(go('/api/me', token=T)[1]['me']['stats'] == {'played': 4, 'won': 2, 'drawn': 1, 'lost': 1} and go('/api/me', token=T2)[1]['me']['stats']['won'] == 1, 'statistiche')
    go('/internal/match', key='k', p0=one['id'], p1=two['id'], winner=0, turns=7, secs=300, reason='fine', rules={'goal': 5, 'ladder': True})
    ok(go('/api/me', token=T)[1]['me']['stats']['played'] == 4 and len(go('/api/matches', token=T)[1]['matches']) == 5, 'un duello della Scalata resta nello storico ma non tra le stanze online')
    with app.db() as c: c.execute('delete from matches where id=(select max(id) from matches)')
    m = go('/api/matches', token=T2)[1]['matches']; ok([x['result'] for x in m] == ['patta', 'vinta', 'persa', 'persa'] and m[0]['foe'] == 'Mario', 'storico')
    ok(go('/api/save_decks', token=T, decks={'Mio': ['01_BLUE'] * 25})[0] == 200 and go('/api/decks', token=T)[1]['decks']['Mio'][0] == '01_BLUE', 'mazzi')
    ok(go('/api/save_decks', token=T, decks={'Mio': [1]})[0] == 400, 'mazzi non validi')
    # Storia: un dispositivo alla volta
    st = lambda what, tok=None, **d: go('/api/story_' + what, token=tok or T, **d)[1]
    a = st('open', device='pc', label='PC'); ok(a['data'] is None and a['rev'] == 0 and a['lease'], 'storia nuova')
    ok(st('save', lease=a['lease'], data={'step': 3, 'name': 'è'})['rev'] == 1, 'storia salvata')
    ok(st('open', device='tel', label='Telefono') == {'busy': True, 'label': 'PC'}, 'altro dispositivo: avviso, senza prendere il posto')
    ok(st('save', lease=a['lease'], data={'step': 4})['rev'] == 2, 'dopo il solo avviso il primo continua')
    b = st('open', device='tel', label='Telefono', take=True); ok(b['data'] == {'step': 4} and b['rev'] == 2 and not b['mine'], 'confermato: riceve l\'ultimo salvataggio')
    ok(st('save', lease=a['lease'], data={'step': 9}) == {'lost': True, 'label': 'Telefono', 'forced': True} and st('ping', lease=a['lease'])['lost'], 'il primo non puo\' piu\' scrivere')
    ok(st('save', lease=b['lease'], data={'step': 5})['rev'] == 3 and st('ping', lease=b['lease']) == {}, 'il secondo si\'')
    st('close', lease=a['lease']); ok('busy' in st('open', device='pc', label='PC'), 'chi ha perso il posto non puo\' chiuderla all\'altro')
    e = st('open', device='tel', label='Telefono'); ok('lease' in e and e['mine'], 'lo stesso dispositivo rientra senza avviso')
    st('close', lease=e['lease']); f = st('open', device='pc', label='PC'); ok(f['data'] == {'step': 5}, 'chiusa di la\', si apre qui senza avviso')
    with app.db() as c: c.execute('update stories set seen=seen-200')
    g = st('open', device='tel', label='Telefono'); ok('lease' in g and st('save', lease=f['lease'], data={'step': 1}) == {'lost': True, 'label': 'Telefono', 'forced': False}, 'dispositivo sparito: si prende il posto senza avviso')
    ok(go('/api/story_save', token=T, lease=g['lease'], data=[1])[0] == 400 and go('/api/story_save', token=T, lease=g['lease'], data={'x': 'a' * 100001})[0] == 400, 'storia non valida o enorme')
    ok(st('open', T2, device='pc', label='PC')['data'] is None and st('save', T2, lease=g['lease'], data={})['lost'], 'ognuno ha la sua')
    # Premi e immagine
    me = lambda tok: go('/api/me', token=tok)[1]['me']
    ok(me(T)['awards'] == {} and me(T)['avatar'] == '', 'all\'inizio niente premi')
    L = st('open', device='pc', label='PC', take=True)['lease']
    st('save', lease=L, data={'phase': 'over', 'best': 20, 'dark_best': 9}); ok(me(T)['awards'] == {}, 'un passo prima della fine non basta')
    for strange in ('21', True, None, [30]): st('save', lease=L, data={'phase': 'over', 'best': strange})
    ok(me(T)['awards'] == {}, 'valori strani non danno premi')
    st('save', lease=L, data={'phase': 'end', 'best': 21}); w = me(T)['awards']; ok(list(w) == ['story'] and w['story'] > 1e9, 'Storia vinta: stella')
    st('save', lease=L, data={'phase': 'packs', 'best': 21}); ok(me(T)['awards'] == w, 'ricominciando resta, con la sua data')
    st('save', lease=L, data={'phase': 'segreta:end', 'best': 21, 'dark_best': 10}); ok(set(me(T)['awards']) == {'story', 'dark'}, 'Storia Segreta: stella nera')
    st('save', lease=L, data={'step': 5}); ok(len(me(T)['awards']) == 2, 'i premi non si perdono')
    ok(go('/api/avatar', token=T, avatar='23_BLUE')[1]['me']['avatar'] == '23_BLUE', 'immagine scelta')
    ok(all(go('/api/avatar', token=T, avatar=x)[0] == 400 for x in ('../x', '23_blue', 5, 'x' * 50)) and me(T)['avatar'] == '23_BLUE', 'immagini non valide')
    p = go('/api/profile', token=T2, username='mario')[1]['profile']; ok(p['avatar'] == '23_BLUE' and set(p['awards']) == {'story', 'dark'}, 'si vedono nel profilo')
    x = go('/internal/ticket', key='k', ticket=go('/api/ticket', token=T)[1]['ticket'])[1]; ok(x['avatar'] == '23_BLUE' and sorted(x['awards']) == ['dark', 'story'], 'e li riceve il server di gioco')
    # Un database di prima dei premi
    with app.db() as c: c.execute('alter table users drop column awards'); c.execute('alter table users drop column avatar'); c.execute("update stories set data='{\"phase\": \"over\", \"best\": 21}'")
    app.__init__(D + '/a.db', D + '/mail'); ok(list(me(T)['awards']) == ['story'] and me(T)['avatar'] == '' and me(T2)['awards'] in ({}, {'story': me(T2)['awards'].get('story')}), 'chi aveva gia\' vinto riceve la stella')
    st('save', lease=L, data={'step': 5})
    # Pannello amministratore
    adm = lambda what, **d: go('/api/admin_' + what, ip=d.pop('at', '9.9.9.9'), **d)
    ok(adm('login', password='')[0] == 403 and adm('login', password='x')[0] == 403, 'senza password scelta non entra nessuno')
    app.admin_hash = server.hash_pw('segretissima')
    ok(adm('login', password='sbagliata')[0] == 403 and adm('login', password=5)[0] == 400, 'password sbagliata')
    s, r = adm('login', password='segretissima'); A = r['admin']; ok(s == 200 and r['tuning'] == {}, 'amministratore entrato')
    ok(adm('save', tuning={})[0] == 403 and adm('save', admin='x', tuning={})[0] == 403 and adm('undo', admin=T)[0] == 403 and adm('save', token=T, admin=T, tuning={})[0] == 403, 'un giocatore non puo\' pubblicare')
    v = {'stages': {'0': {'goal': 5, 'name': 'Il Custode'}}, 'phases': {}, 'cards': {}, 'tales': {'intro': {'lines': ['È l\'ora']}}}
    ok(adm('save', admin=A, tuning=v)[1]['tuning'] == v and go('/api/tuning')[1]['tuning'] == v, 'pubblicato: lo leggono tutti')
    ok(all(adm('save', admin=A, tuning=t)[0] == 400 for t in (None, [], {'altro': {}}, {'stages': 3}, {'stages': {'0': 1}}, {'cards': {'all': {'x': 'a' * 100001}}})), 'valori non validi')
    adm('save', admin=A, tuning={'stages': {}}); ok(adm('undo', admin=A)[1]['tuning'] == v and adm('undo', admin=A)[1]['rev'] == 0 and adm('undo', admin=A)[0] == 400, 'si torna indietro, fino ai valori originali')
    for i in range(8): adm('login', at='6.6.6.6', password='no')
    ok(adm('login', at='6.6.6.6', password='segretissima')[0] == 429 and adm('login', password='segretissima')[0] == 200, 'chi tira a indovinare viene fermato, gli altri no')
    app.admins = {k: 0 for k in app.admins}; ok(adm('save', admin=A, tuning=v)[0] == 403, 'accesso scaduto')
    d = go('/api/export', token=T)[1]['dump']; ok(d['storia'] == {'step': 5}, 'la storia e\' nei dati esportati')
    d = go('/api/export', token=T)[1]['dump']; ok(len(d['partite']) == 4 and d['mazzi'] and d['profilo']['email'] == 'm@x.it' and 'pw' not in str(d), 'esportazione completa, senza password')
    ok(go('/api/forgot', email='nessuno@x.it') == go('/api/forgot', email='m@x.it'), 'il recupero non rivela chi e\' iscritto')
    c = code('m@x.it'); ok(go('/api/reset', email='m@x.it', code='1', password='nuovissima')[0] == 400, 'recupero con codice sbagliato')
    s, r = go('/api/reset', email='m@x.it', code=c, password='nuovissima'); ok(s == 200 and go('/api/me', token=T)[0] == 401, 'password recuperata, vecchi accessi chiusi'); T = r['token']
    go('/api/forgot', email='l@x.it'); c = code('l@x.it')
    for i in range(5): go('/api/reset', email='l@x.it', code='x', password='nuovissima')
    ok(go('/api/reset', email='l@x.it', code=c, password='nuovissima')[0] == 400, 'dopo 5 errori il codice non vale piu\'')
    ok(go('/api/password', token=T, old='no', password='password9')[0] == 400 and go('/api/password', token=T, old='nuovissima', password='password9')[0] == 200, 'cambio password')
    ok(go('/api/email', token=T, old='password9', email='l@x.it')[0] == 400, 'email di un altro')
    go('/api/email', token=T, old='password9', email='n@x.it'); before = go('/api/me', token=T)[1]['me']['email']
    ok(before == 'm@x.it' and go('/api/verify', token=T, code=code('n@x.it'))[1]['me']['email'] == 'n@x.it', 'cambio email solo dopo il codice')
    ok([go('/api/login', ip='9.9.9.9', who='Luigi', password='x')[0] for _ in range(12)][-1] == 429, 'limite ai tentativi')
    many = [go('/api/register', ip='7.7.7.7', username=f'gruppo{i}', email=f'gruppo{i}@x.it', password='password1') for i in range(41)]
    ok(all(x[0] == 200 for x in many[:40]) and many[40][0] == 429 and '60 minuti' in many[40][1]['error'], 'un gruppo sulla stessa rete puo\' registrarsi, con un limite')
    ok(go('/api/delete', token=T, old='no')[0] == 400 and go('/api/delete', token=T, old='password9')[0] == 200 and go('/api/me', token=T)[0] == 401, 'eliminazione')
    ok(go('/api/matches', token=T2)[1]['matches'][0]['foe_name'] == 'Giocatore eliminato', 'le partite restano all\'avversario, senza nome')
    ok(go('/api/__init__', token=T2)[0] == 404 and go('/run/x')[0] == 404 and go('/api/nulla', token=T2)[0] == 404, 'indirizzi inesistenti')
print('account:', 'tutto OK' if not bad else f'{bad} ERRORI'); sys.exit(bad > 0)
