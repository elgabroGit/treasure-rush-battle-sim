"""Prove della Scalata:  python account/test_ladder.py [economia]   ("economia" stampa quanto si guadagna e si compra)"""
import json, os, sys, tempfile, threading
sys.path.insert(0, os.path.dirname(__file__)); os.environ['INTERNAL_KEY'] = 'k'
import server, ladder
bad = 0
def ok(x, what):
    global bad; bad += not x; print('OK      ' if x else 'FALLITO ', what)
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as D:
    app = server.App(D + '/a.db', D + '/mail'); app.admin_hash = server.hash_pw('segretissima')
    def go(p, key='', **d): return app.run(p, d, '1.1.1.1', key)
    def new(n): return go('/api/register', username=n, email=n + '@x.it', password='password1')[1]['token']
    def put(uid, **v):
        with app.db() as c: c.execute('update ladder set ' + ','.join(k + '=?' for k in v) + ' where user=?', (*v.values(), uid))
    M, L = new('Mario'), new('Luigi')
    lad = lambda what='', tok=None, **d: go('/api/ladder' + ('_' + what if what else ''), token=tok or M, **d)
    inn = lambda what, **d: go('/internal/ladder_' + what, 'k', **d)
    r = lad()[1]; ok(not r['started'] and set(r['starters']) == {'BLUE', 'RED', 'GREEN'} and all(len(x['deck']) == 25 and len(x['extra']) == 5 for x in r['starters'].values()), 'tre mazzi di partenza da 25 carte piu\' 5')
    ok(lad('pack')[0] == 400 and inn('enter', user=1)[0] == 400, 'prima di iniziare non si fa nulla')
    ok(lad('start', starter='WHITE')[0] == 400 and lad('start', starter=['x'])[0] == 400, 'mazzo di partenza inventato')
    s, r = lad('start', starter='BLUE'); ok(s == 200 and r['tokens'] == 10 and r['points'] == 0 and sum(r['pool'].values()) == ladder.POOL and len(r['decks'][r['chosen']]) == 25, 'si parte con 10 Token e 30 carte')
    ok(lad('start', starter='RED')[0] == 400, 'non si ricomincia')
    ok(go('/api/me', token=M)[1]['me']['ladder']['points'] == 0 and set(go('/api/profile', token=L, username='Mario')[1]['profile']['ladder']) == {'points', 'best', 'won', 'lost', 'drawn', 'reached'} and go('/api/me', token=L)[1]['me']['ladder'] is None, 'rank nel profilo, per tutti, ma senza Token')
    # Token
    ok(lad('pack')[0] == 400 and lad()[1]['tokens'] == 10, 'i primi 10 Token non si spendono')
    put(1, tokens=15); ok(lad('pack')[0] == 400, 'con 15 una bustina da 6 non si compra')
    put(1, tokens=18); s, r = lad('pack'); ok(s == 200 and r['tokens'] == 12 and len(r['got']) == 5 and sum(r['pool'].values()) == 35, 'bustina: 5 carte per 6 Token')
    put(1, tokens=16); res = []; ts = [threading.Thread(target=lambda: res.append(lad('pack')[0])) for _ in range(6)]
    [t.start() for t in ts]; [t.join() for t in ts]; ok(sorted(res) == [200] + [400] * 5 and lad()[1]['tokens'] == 10, 'sei richieste insieme: se ne paga e se ne apre una sola')
    shop = lad()[1]['shop']; ok(len(set(shop)) == 6 and shop == lad()[1]['shop'], 'negozio del giorno')
    put(1, tokens=200, pool='{"07_BLUE":30}'); k = next(x for x in shop if x != '07_BLUE'); s, r = lad('buy', card=k); ok(s == 200 and r['tokens'] == 200 - r['numbers']['price ' + ladder.rarity(k)] and r['pool'][k] == 1, 'acquisto')
    for _ in range(3): s = lad('buy', card=k)[0]
    ok(s == 400 and lad()[1]['pool'][k] == ladder.normal_card(k)['limit'], 'non si comprano copie inutili')
    ok(lad('buy', card=next(x for x in ladder.CARDS if x not in shop))[0] == 400 and lad('buy', card='00_VOID')[0] == 400 and lad('buy', card=7)[0] == 400, 'solo le carte in vendita')
    # Mazzi e materiali
    ok(lad('decks', decks={'A': ['01_RED']}, chosen='A')[0] == 400 and lad('decks', decks={}, chosen='A')[0] == 400 and lad('decks', decks={'A': [1]})[0] == 400, 'mazzi con carte che non si hanno')
    put(1, pool='{"07_BLUE":4,"01_BLUE":26}'); ok(lad('decks', decks={'A': ['07_BLUE'] * 3, 'B': []}, chosen='B')[1]['chosen'] == 'B', 'piu\' mazzi, anche incompleti')
    s, r = lad('shard', cards={'07_BLUE': 1}); ok(s == 200 and r['shards'] == 5 and r['gain'] == 5 and r['pool']['07_BLUE'] == 3, 'sbriciolata una copia in piu\'')
    ok(lad('shard', cards={'07_BLUE': 1})[0] == 400, 'le carte usate in un mazzo non si sbriciolano')
    ok(all(lad('shard', cards=x)[0] == 400 for x in ({}, {'01_BLUE': 27}, {'01_BLUE': -1}, {'01_BLUE': 0.5}, {'x': 1}, {'01_BLUE': True}, {'01_BLUE': 5}, None)) and lad()[1]['pool']['01_BLUE'] == 26, 'richieste strane, o meno di 25 carte')
    ok(lad('craft', card='23_BLUE')[0] == 400, 'senza Frammenti non si crea'); put(1, shards=1000)
    s, r = lad('craft', card='23_BLUE'); ok(s == 200 and r['pool']['23_BLUE'] == 1 and r['shards'] == 1000 - r['numbers']['craft ' + ladder.rarity('23_BLUE')], 'carta creata')
    ok(all(ladder.NUMBERS['craft ' + x][2] > ladder.NUMBERS['shard ' + x][2] for x in ladder.RARITIES), 'creare costa piu\' di quanto rende sbriciolare')
    # Amministratore
    A = go('/api/admin_login', password='segretissima')[1]['admin']; adm = lambda what='', **d: go('/api/admin_ladder' + ('_' + what if what else ''), **d)
    ok(adm()[0] == 403 and adm('save', token=M, admin=M, rules={})[0] == 403 and adm('undo')[0] == 403, 'le regole le cambia solo l\'amministratore')
    ok(all(adm('save', admin=A, rules=x)[0] == 400 for x in (None, {'numbers': {'pack': 0}}, {'numbers': {'x': 1}}, {'numbers': {'pack': '3'}}, {'cards': {'01_BLUE': {'limit': 4}}}, {'cards': {'01_BLUE': {'ban': 1}}}, {'cards': {'01_BLUE': 3}}, {'numbers': 3})), 'valori non validi')
    rules = {'numbers': {'pack': 9, 'win_tokens': 4}, 'cards': {'07_BLUE': {'limit': 0}, '01_BLUE': {'ban': True, 'pack': False, 'shop': True}}}
    r = adm('save', admin=A, rules=rules)[1]['rules']; ok(r == {'numbers': {'pack': 9}, 'cards': {'07_BLUE': {'limit': 0}, '01_BLUE': {'ban': True, 'pack': False}}}, 'si salvano solo le differenze')
    r = lad()[1]; ok(r['numbers']['pack'] == 9 and r['limits'] == {'07_BLUE': 0, '01_WHITE': 0} and '01_BLUE' in r['bannable'] and '01_WHITE' not in r['bannable'] and '01_BLUE' not in r['packs'], 'il giocatore riceve le regole nuove')
    was = app.db().execute('select pool, shards from ladder where user=1').fetchone(); put(1, shards=9000, pool='{"07_BLUE":1}')
    s, r = lad('craft', card='07_BLUE'); lad('craft', card='07_BLUE'); [lad('craft', card='07_BLUE') for _ in range(3)]; ok(s == 200 and lad()[1]['pool']['07_BLUE'] == 6, 'una carta bannata si crea, senza limite di copie')
    ok(lad('craft', card='01_WHITE')[0] == 200 and lad('craft', card='01_WHITE')[0] == 200 and all('07_BLUE' not in x and '01_WHITE' not in x for x in lad()[1]['decks'].values()), 'bannata creata: resta fuori dai mazzi'); put(1, shards=was['shards'], pool=was['pool'])
    def decks(pool, **ds): lad('seen', deck='A'); put(1, pool=json.dumps(pool), decks=json.dumps(ds), chosen='A')
    decks({'07_BLUE': 3, '01_BLUE': 3, '02_BLUE': 2}, A=['07_BLUE', '07_BLUE', '01_BLUE'], B=['01_BLUE'])
    r = lad()[1]; ok(len(r['decks']['A']) == 3 and '07_BLUE' not in r['decks']['A'] and r['pool'] == {'07_BLUE': 3, '01_BLUE': 3, '02_BLUE': 2} and r['decks']['B'] == ['01_BLUE'], 'bannata sostituita con carte possedute, e non si perde')
    ok(r['fixed'] == {'A': {'out': ['07_BLUE'] * 2, 'in': r['decks']['A'][1:], 'gift': [], 'seen': False}}, f"avviso sul mazzo {r['fixed']}")
    ok(lad('seen')[1]['fixed']['A']['seen'] and lad('seen', deck='A')[1]['fixed'] == {}, 'avviso letto')
    decks({'07_BLUE': 3, '01_BLUE': 1}, A=['07_BLUE'] * 3 + ['01_BLUE'])
    s, e = inn('enter', user=1); r = lad()[1]; g = r['fixed']['A']['gift']; ok(s == 200 and len(e['deck']) == 4 and len(g) == 3 and all(ladder.rarity(k) == 'Comune' for k in g) and sum(r['pool'].values()) == 7 and r['pool']['07_BLUE'] == 3, f'senza altre carte arrivano Comuni in regalo {g}')
    ok(inn('enter', user=1)[1]['pool'] == r['pool'] and lad()[1]['pool'] == r['pool'], 'il regalo arriva una volta sola')
    # Bot spenti
    now = go('/api/admin_ladder', admin=A)[1]['rules']; rules = lambda n: go('/api/admin_ladder_save', admin=A, rules={'numbers': now['numbers'] | n, 'cards': now['cards']})
    ok(inn('enter', user=1)[1]['bots'] is True and 'name' in inn('bot', user=1)[1], 'bot accesi in partenza'); ok(rules({'bots': 2})[0] == 400 and rules({'bots': 0})[0] == 200 and inn('enter', user=1)[1]['bots'] is False and inn('bot', user=1)[1] == {'off': True} and lad()[1]['numbers']['bots'] == 0, 'bot spenti: nessun avversario finto')
    go('/api/admin_ladder_undo', admin=A); ok('name' in inn('bot', user=1)[1], 'riaccesi')
    r2 = lad('decks', decks={'A': r['decks']['A'] + ['07_BLUE'] * 3}, chosen='A')[1]; ok(r2['pool'] == r['pool'] and '07_BLUE' not in r2['decks']['A'], 'rimettere una bannata non regala carte')
    ok(lad('decks', decks={'Z': ['01_BLUE']}, chosen='Z')[1]['fixed'] == {}, 'un mazzo eliminato non lascia avvisi')
    decks({'07_BLUE': 3, '01_BLUE': 1}, A=['07_BLUE', '01_BLUE']); res = []; ts = [threading.Thread(target=lambda: res.append(lad()[0])) for _ in range(6)]
    [t.start() for t in ts]; [t.join() for t in ts]; ok(res == [200] * 6 and sum(lad()[1]['pool'].values()) == 5, 'sei richieste insieme: un regalo solo')
    put(1, pool='{"07_BLUE":3,"01_BLUE":3}', decks='{"A":["01_BLUE"],"B":["01_BLUE","01_BLUE","01_BLUE"]}', chosen='A')
    put(1, chosen='B'); ok(inn('enter', user=1)[0] == 200, 'chi dopo i ban ha meno di 25 carte gioca con quelle che restano')
    many = [app.draw({f'odds {x}': ladder.NUMBERS[f'odds {x}'][2] for x in ladder.RARITIES}, {k: ladder.normal_card(k) | ({'limit': 0} if k == '07_BLUE' else {}) for k in ladder.CARDS}) for _ in range(20000)]
    share = {x: sum(ladder.rarity(k) == x for k in many) / 200 for x in ladder.RARITIES}; ok('07_BLUE' not in many and abs(share['Rara'] - 8.5) < 1 and abs(share['Comune'] - 60) < 2, f'probabilita\' delle bustine {share}')
    ok(adm('save', admin=A, rules={'cards': {'01_WHITE': {'limit': 1}}})[1]['rules']['cards'] == {'01_WHITE': {'limit': 1}} and lad()[1]['limits'] == {} and '01_WHITE' in lad()[1]['bannable'], "Olam'Akhel si puo' riammettere"); adm('undo', admin=A)
    tick = lambda: go('/internal/ticket', key='k', ticket=go('/api/ticket', token=M)[1]['ticket'])[1]['free_min']
    was = tick(); adm('save', admin=A, rules={'numbers': {'free_min': 9}}); now = tick(); adm('undo', admin=A); ok((was, now, tick()) == (5, 9, 5), 'minuti per un turno nelle stanze libere')
    adm('undo', admin=A); ok(lad()[1]['numbers']['pack'] == 6 and adm('undo', admin=A)[0] == 400, 'si torna ai valori di prima')
    # Un giocatore modificato dall'amministratore
    cl = lambda what='', **d: go('/api/admin_climber' + ('_' + what if what else ''), **({'admin': A, 'user': 1} | d))
    put(1, points=50, best=70, tokens=12, pool='{"01_BLUE":3,"02_BLUE":3}', decks='{"A":["01_BLUE","01_BLUE"]}', chosen='A')
    ok(all(cl(w, admin=M)[0] == 403 for w in ('', 'save', 'undo', 'start')), 'i giocatori li cambia solo l\'amministratore')
    was = cl()[1]; ok(was['started'] and was['points'] == 50 and was['undo'] == 0 and cl('undo')[0] == 400, 'scheda del giocatore')
    ok(all(cl('save', **x)[0] == 400 for x in ({'set': {'points': -1}}, {'set': {'tokens': 9}}, {'set': {'x': 1}}, {'set': {'points': True}}, {'set': {'points': 1.5}}, {'set': 3}, {'pool': {'99_X': 1}}, {'pool': {'01_BLUE': 100}}, {'pool': {'00_VOID': 1}}, {'awards': {'x': True}}, {'awards': {'dark': 1}}, {'user': 99}, {'user': 'x'})) and cl()[1] == was, 'modifiche non valide: non cambia niente')
    r = cl('save', set={'points': 1210, 'tokens': 40.0, 'shards': 9}, pool={'01_BLUE': 0, '05_RED': 2}, awards={'dark': True})[1]
    ok((r['points'], r['best'], r['tokens'], r['shards'], r['pool']) == (1210, 1210, 40, 9, {'02_BLUE': 3, '05_RED': 2}) and 'dark' in r['awards'] and '01_BLUE' not in r['decks']['A'] and len(r['decks']['A']) == 2, 'rank, Token, carte e premi cambiati, mazzi in regola')
    ok(lad()[1]['points'] == 1210 and go('/api/me', token=M)[1]['me']['awards'].keys() == {'dark', 'gems30'}, 'il giocatore li vede')
    cl('save', set={'points': 0, 'best': 0}, awards={'dark': False}); ok(cl()[1]['best'] == 0 and list(cl()[1]['awards']) == ['gems30'], 'si puo\' anche togliere')
    cl('undo'); r = cl('undo')[1]; ok({k: v for k, v in r.items()} == was, 'annullando due volte torna com\'era')
    ok(cl(user=2)[1]['started'] is False and cl('save', user=2, set={'points': 5})[0] == 400 and cl('start', user=2, starter='GREEN')[1]['tokens'] == 10, 'chi non ha iniziato si puo\' far partire')
    # Premi
    me = lambda t=M: go('/api/me', token=t)[1]; names = lambda: set(me()['me']['awards'])
    cl('undo'); cl('save', set={'tokens': 200, 'gained': 99, 'earned': 20, 'packs': 4, 'crushed': 0, 'won': 9, 'quick': 0}, pool={}); go('/api/news_seen', token=M, keys=list(ladder.PRIZE) + ['dark'])
    ok(not names() & {'cards100', 'packs5', 'wins10', 'quick1'} and me()['me']['progress']['packs5'] == [4, 5], f"a un passo dai premi {names()}")
    r = lad('pack')[1]; ok({'cards100', 'packs5'} <= names() and 'packs10' not in names() and set(r['news']) == {'cards100', 'packs5'}, f"una bustina: carte e bustine contate, con l'avviso {r.get('news')}")
    go('/api/news_seen', token=M, keys=['packs5']); ok(me()['news'] == ['cards100'], 'un avviso letto non torna'); go('/api/news_seen', token=M, keys=['cards100']); ok('news' not in me(), 'letti tutti')
    earned = cl()[1]['earned']; put(1, pool='{"07_BLUE":40}', decks='{"A":[]}'); lad('shard', cards={'07_BLUE': 5}); x = cl()[1]; ok(x['crushed'] == 5 and 'crush5' in names() and x['gained'] == 104 and x['earned'] == earned, 'sbriciolare e spendere non tolgono niente')
    put(1, pool=json.dumps({k: 1 for k in ladder.CARDS if ladder.rarity(k) in ('Comune', 'Non Comune')})); lad(); ok('set2' in names() and 'set3' not in names(), 'raccolta completa fino a Non Comune')
    put(1, pool=json.dumps({k: 1 for k in ladder.CARDS if k != '01_WHITE'})); lad(); ok({'set3', 'set4'} <= names(), 'le bannate non servono')
    fast = lambda game, **d: inn('end', game=game, players=[dict(user=1, result=1, foe='x', foe_points=0, bot=True)], **d)
    fast('q1', turns=1, quit=True); fast('q2', turns=2); ok('quick1' not in names() and 'wins10' in names(), 'un abbandono al primo turno non e\' un colpo di fulmine'); fast('q3', turns=1); ok('quick1' in names(), 'vittoria in un turno')
    # Il premio di chi li ha tutti
    need = lambda: me()['me']['progress']['winner']; rest = set(ladder.PRIZE) | set(ladder.SETS)
    cl('save', set={'gained': 999, 'earned': 2000, 'packs': 100, 'crushed': 100, 'won': 10, 'quick': 1, 'points': 1199, 'best': 1199}, awards={'story': True}); ok(rest <= names() and need() == [26 - 1, 27] and 'winner' not in names(), f"mancano la Stella Nera e Maestro {need()}")
    cl('save', awards={'dark': True}); ok(need() == [26, 27] and 'winner' not in names(), 'senza Maestro non basta')
    cl('save', set={'points': 1200}); ok('winner' in names() and 'winner' in me()['news'] and need() == [27, 27] and me()['me']['face'] == {'badge': 'winner'}, f'li ha tutti {need()}')
    cl('save', set={'points': 0}); ok('winner' in names(), 'scendere di rank non lo toglie')
    cl('save', set={'packs': 99}); ok('winner' not in names() and 'packs60' in names(), 'il pannello, togliendo un premio, toglie anche questo')
    fast('w1', turns=9); lad('pack'); ok('winner' in names(), 'l\'ultimo che mancava lo riporta'); cl('undo'); cl('save', awards={'winner': False}, set={'best': 0, 'points': 0}); ok('winner' not in names(), 'si toglie a mano')
    cl('save', awards={'winner': True}); ok('winner' in names(), 'e si da\' a mano'); cl('save', awards={'winner': False, 'story': False, 'dark': False}, set={'packs': 6, 'crushed': 5, 'gained': 200, 'earned': 300})
    go('/api/news_seen', token=M, keys=me().get('news', []))
    go('/api/admin_save', admin=A, tuning={'prizes': {'quick1': {'goal': 3}}}); q = cl()[1]['quick']; fast('q4', turns=3); fast('q5', turns=4); ok(cl()[1]['quick'] == q + 1, 'i turni si cambiano dal pannello'); go('/api/admin_undo', admin=A)
    cl('save', set={'packs': 2}); ok('packs5' not in names() and 'crush5' in names() and 'set4' in names(), 'abbassando un numero dal pannello il suo premio si toglie, gli altri no')
    T = lambda p: go('/api/admin_save', admin=A, tuning={'prizes': p})[0]; ok(T({'packs5': {'goal': 2, 'name': 'X'}}) == 200 and lad()[0] == 200 and 'packs5' in names() and me()['me']['progress']['packs10'] == [2, 10], 'soglia cambiata dal pannello')
    go('/api/admin_undo', admin=A)
    face = lambda: inn2(go('/api/ticket', token=M)[1]['ticket']); inn2 = lambda t: {k: v for k, v in go('/internal/ticket', key='k', ticket=t)[1].items() if k in ('badge', 'rank')}
    bd = lambda v: go('/api/badge', token=M, badge=v)[0]; pts = cl()[1]['points']
    ok(face() == {'badge': 'rank', 'rank': pts}, f'senza una scelta si vede il rank {face()}'); cl('save', awards={'story': True}); ok(face() == {'badge': 'story'}, 'o la stella, se c\'e\'')
    ok(bd('dark') == 400 and bd('x') == 400 and bd('crush5') == 200 and face() == {'badge': 'crush5'} and lad('top')[1]['top'][0]['badge'] == 'crush5' and go('/api/profile', token=L, username='Mario')[1]['profile']['face'] == {'badge': 'crush5'}, 'premio scelto, solo fra i propri')
    ok(bd('none') == 200 and face() == {'badge': ''} and bd('rank') == 200 and face()['badge'] == 'rank' and bd('') == 200, 'nessuno, o il rank'); cl('save', awards={'story': False})
    ok(go('/api/badge', token=L, badge='rank')[0] == (200 if lad(tok=L)[1]['started'] else 400), 'il rank solo a chi gioca la Scalata')
    with app.db() as c:   # un database di prima della 3.1
        c.execute('update users set awards=?, news=? where id=1', ('{}', '[]')); c.execute('update ladder set tokens=60, pool=? where user=1', ('{"07_BLUE":120}',)); c.commit()
        for k in ladder.COUNTS: c.execute(f'alter table ladder drop column {k}')
    app.__init__(D + '/a.db'); app.admin_hash = server.hash_pw('segretissima'); ok({'cards100', 'gems30'} <= names() and 'packs5' not in names(), f'chi giocava gia\' riceve i premi che si possono ricavare {names()}')
    A = go('/api/admin_login', password='segretissima')[1]['admin']
    with app.db() as c: c.execute('delete from ladder where user=2'); c.execute("delete from ladder_log"); c.execute('update ladder set won=0, lost=0, drawn=0, points=0, best=0')
    # Risultati
    lad('start', tok=L, starter='RED'); put(1, points=50, tokens=10)
    end = lambda game, a, b, pa=50, pb=0: inn('end', game=game, players=[dict(user=1, result=a, foe='Luigi', foe_points=pb, bot=False), dict(user=2, result=b, foe='Mario', foe_points=pa, bot=False)])
    end('g1', 1, -1); a, b = lad()[1], lad(tok=L)[1]; ok((a['points'], a['tokens'], a['won']) == (73, 14, 1) and (b['points'], b['tokens'], b['lost']) == (0, 10, 1), 'vittoria e sconfitta: mai sotto 0 punti e 10 Token')
    end('g1', 1, -1); ok(lad()[1]['points'] == 73 and len(lad()[1]['log']) == 1, 'lo stesso risultato due volte conta una volta')
    end('g2', -1, 1); ok((lad()[1]['points'], lad()[1]['tokens'], lad()[1]['best']) == (61, 12, 73), 'sconfitta: meno punti e meno Token, il record resta')
    end('g3', 0, 0); ok(lad()[1]['drawn'] == 1 and lad()[1]['points'] == 61, 'patta: non cambia niente')
    with app.db() as c:
        for g, at, dp in (('z1', 111, 160), ('z2', 222, -30), ('z3', 333, 150)): c.execute("insert into ladder_log(user,game,at,foe,foe_points,bot,result,points,tokens) values(1,?,?,'x',0,1,1,?,0)", (g, at, dp))
    w = go('/api/me', token=M)[1]['me']['ladder']['reached']; ok(w[1:] == [111, 333], f'quando ha raggiunto ogni gradino: {w}')
    with app.db() as c: c.execute("delete from ladder_log where game like 'z%'")
    t = lad('top')[1]['top']; ok([x['username'] for x in t] == ['Mario', 'Luigi'] and lad(tok=L)[1]['place'] == 2, 'classifica')
    for div in range(5):
        put(1, points=div * 300 + 20, tokens=25); bots = [inn('bot', user=1)[1] for _ in range(120)]
        brains = {b['brain'] for b in bots}; ok(brains == [{0, 1}, {1}, {1, 2}, {2}, {3}][div] and all(ladder.division(b['points']) in (div, min(4, div + 1)) and 22 <= b['tokens'] <= 28 and len(b['deck']) == 25 and 3 <= len(b['name']) <= 16 for b in bots), f'bot di {ladder.DIVISIONS[div]}: computer {sorted(brains)}')
    d = go('/api/export', token=M)[1]['dump']; ok(len(d['scalata']['partite']) == 3, 'la Scalata e\' nei dati esportati')
    # azzerare un giocatore, e tornare indietro
    with app.db() as c: c.execute("update users set awards=?, badge='story' where id=1", (json.dumps({'story': 5, 'wins10': 7}),))
    was, me = lad()[1], go('/api/me', token=M)[1]['me']; games = lambda: app.db().execute('select count(*) from ladder_log where user=1').fetchone()[0]; n = games()
    ok([go('/api/admin_climber_reset', user=1, **x)[0] for x in ({}, {'admin': M}, {'token': M})] == [403] * 3 and cl('reset', user=99)[0] == 400, 'azzera: solo l\'amministratore, e solo chi esiste')
    s, r = cl('reset'); z = go('/api/me', token=M)[1]['me']
    ok(s == 200 and not r['started'] and r['awards'] == {} and r['undo'] > 0 and not lad()[1]['started'] and z['awards'] == {} and z['badge'] == '' and not z['ladder'] and games() == 0, 'azzerato: niente Scalata, duelli e premi')
    ok(cl('reset')[0] == 400, 'niente da azzerare due volte')
    ok(lad('start', starter='RED')[0] == 200 and lad()[1]['points'] == 0, 'il giocatore ricomincia da capo')
    s, r = cl('undo'); now = lad()[1]; ok(s == 200 and all(now[k] == was[k] for k in ('points', 'tokens', 'pool', 'decks', 'won')) and me['awards'].items() <= go('/api/me', token=M)[1]['me']['awards'].items() and go('/api/me', token=M)[1]['me']['badge'] == 'story' and games() == n, 'annullato: torna tutto')
    cl('reset'); ok(cl('undo')[0] == 200 and lad()[1]['pool'] == was['pool'], 'annullato senza aver ricominciato')
    # ricette
    rc = lambda i=0, w='players': go('/api/admin_ladder_recipes', admin=A)[1]['ranks'][i][w]; X = (['01_BLUE', '02_BLUE', '03_BLUE'] * 9)[:25]; Y = X[:-2] + ['05_RED'] * 2; Z = ['01_RED', '02_RED', '03_RED'] * 9
    with app.db() as c: c.execute('delete from ladder_decks')
    put(1, points=0); put(2, points=0); gm = lambda g, res, deck, u=1, bot=True, **x: inn('end', game=g, players=[{'user': u, 'result': res, 'foe': 'x', 'foe_points': 0, 'bot': bot, 'deck': deck} | x])
    ok(go('/api/admin_ladder_recipes', admin=M)[0] == 403 and rc() == [], 'ricette: solo l\'amministratore, e all\'inizio vuote')
    gm('r1', 1, X, foe_deck=Z); gm('r1', 1, X, foe_deck=Z); put(1, points=0); gm('r2', 1, X[::-1], bot=False); put(1, points=0); gm('r3', -1, Y); put(1, points=0); gm('r4', 1, X); put(2, points=0); gm('r5', 1, Z, u=2); put(1, points=0)
    a = rc(); ok(len(a) == 2 and (a[0]['won'], a[0]['lost'], a[0]['human'], a[0]['human_won'], a[0]['variants']) == (3, 1, 1, 1, 2) and sorted(a[0]['deck']) == sorted(X) and a[0]['names'] == ['Mario'], f'mazzi quasi uguali insieme, risultati doppi no {[(x["won"], x["lost"], x["variants"]) for x in a]}')
    for i in range(6): gm(f's{i}', 1, X); put(1, points=0)
    a = rc(); ok(a[0]['won'] == 9 and a[1]['won'] == 1 and rc(0, 'bots')[0]['lost'] == 1 and rc(0, 'bots')[0]['deck'] == sorted(Z), '9 su 10 sta davanti a 1 su 1, e i bot si contano a parte')
    put(1, points=700); gm('t1', 1, X); ok(rc(2)[0]['won'] == 1 and rc(0)[0]['won'] == 9, 'ogni rank ha le sue'); gm('t2', 1, ['99_X']); gm('t3', 1, 'x'); gm('t4', 1, None); ok(len(rc(2)) == 1, 'un mazzo strano o assente non si conta'); put(1, points=0)
    put(2, points=0, won=1, pool='{"01_RED":3,"02_RED":3,"03_RED":3,"04_RED":3,"05_RED":3,"06_RED":3,"07_RED":3,"08_RED":3,"09_RED":1}', decks=json.dumps({'A': [f'0{i}_RED' for i in range(1, 9) for _ in range(3)] + ['09_RED']}), chosen='A'); theirs = json.loads(app.db().execute('select decks from ladder where user=2').fetchone()[0])['A']
    now = go('/api/admin_ladder', admin=A)[1]['rules']; share = lambda v: (go('/api/admin_ladder_save', admin=A, rules={'numbers': now['numbers'] | {'bot_decks': v}, 'cards': now['cards']}), [inn('bot', user=1)[1]['deck'] == theirs for _ in range(60)], go('/api/admin_ladder_undo', admin=A))[1]
    ok(all(share(10)) and not any(share(0)) and 12 < sum(share(5)) < 48, 'bot con il mazzo di un giocatore dello stesso rank: sempre, mai, a volte')
    put(2, points=700); ok(not any(share(10)), 'mai quello di un altro rank'); cl('reset'); ok(all('Mario' not in x['names'] for x in rc()), 'azzerando un giocatore spariscono le sue ricette'); cl('undo'); ok(rc()[0]['won'] == 9 and len(go('/api/export', token=M)[1]['dump']['scalata']['mazzi_giocati']) == 3, 'e annullando tornano')
    # azzerare la Storia
    st = lambda w, **x: go('/api/story_' + w, token=M, **x)[1]; mine = lambda: go('/api/me', token=M)[1]['me']
    L1 = st('open', device='pc', label='PC', take=True)['lease']; won = {'phase': 'end', 'best': 21, 'step': 21}; rev = st('save', lease=L1, data=won)['rev']
    with app.db() as c: c.execute("update users set badge='story' where id=1")
    was, old = lad()[1], mine(); ok('story' in old['awards'] and cl('story', admin=M)[0] == 403 and cl('story', user=99)[0] == 400, 'azzera Storia: solo l\'amministratore, e solo chi esiste')
    s, r = cl('story'); new = mine(); ok(s == 200 and r['started'] and 'story' not in new['awards'] and new['badge'] == '' and lad()[1]['points'] == was['points'] and lad()[1]['pool'] == was['pool'], 'Storia azzerata: via la stella, la Scalata resta')
    ok(st('save', lease=L1, data=won) == {'lost': True, 'label': '', 'forced': True} and 'story' not in mine()['awards'], 'chi stava giocando non rimette la vecchia Storia')
    z = st('open', device='pc', label='PC'); ok(z['data'] == ladder.NO_STORY and z['rev'] > rev and not z['mine'], 'il dispositivo riceve una Storia vuota e piu\' nuova'); st('close', lease=z['lease'])
    ok(cl('story')[0] == 400, 'Storia gia\' vuota: niente da azzerare'); cl('undo'); z = st('open', device='pc', label='PC')
    ok(z['data'] == won and mine()['awards'] == old['awards'] and mine()['badge'] == 'story', 'annullato: torna la Storia con la sua stella'); st('close', lease=z['lease'])
    go('/api/delete', token=M, old='password1'); ok(len(lad('top', tok=L)[1]['top']) == 1, 'eliminando l\'account si esce dalla classifica')
    ok(go('/internal/ladder_end', game='x', players=[])[0] == 404 and go('/api/climber', token=L)[0] == 404, 'i risultati li manda solo il server di gioco')
print('scalata:', 'tutto OK' if not bad else f'{bad} ERRORI')
if 'economia' in sys.argv:
    import random
    N = {k: v[2] for k, v in ladder.NUMBERS.items()}
    print('vittorie  partite: rank raggiunto / bustine aperte comprando appena si puo\', tenendo 14 Token')
    for p in (0.4, 0.5, 0.6, 0.7):
        out = []
        for games in (10, 30, 100, 300):
            P = B = 0
            for _ in range(200):
                pts, tok = 0, 10
                for _ in range(games):
                    if random.random() < p: pts += N['win_points']; tok += N['win_tokens']
                    else: pts = max(0, pts - N['lose_points'] - N['lose_more'] * ladder.division(pts)); tok = max(10, tok - N['lose_tokens'])
                    while tok - N['pack'] >= 14: tok -= N['pack']; B += 1
                P += pts
            out.append(f'{games}: {ladder.DIVISIONS[ladder.division(P // 200)]} {P // 200} / {B / 200:.1f}')
        print(f'{p:.0%}', ' | '.join(out))
sys.exit(bad > 0)
