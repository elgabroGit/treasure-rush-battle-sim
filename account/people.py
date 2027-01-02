"""Chi gioca: registrati, ospiti senza account e storico di tutte le partite, per il pannello amministratore.
Di chi non ha un account si conosce solo l'indirizzo IP. E' un dato personale: lo vede solo l'amministratore,
si cancella da solo dopo KEEP secondi e web/privacy.html lo dichiara. Di chi ha un account l'IP non si salva.
account/server.py aggiunge queste richieste alle sue."""
import json, sqlite3, time

KEEP = 90 * 86400
MODES = ('Duello Libero', 'Storia', 'Storia Segreta', 'Tutorial', 'Esperto')
PAGE = 60
ALIVE_S = 90                     # senza notizie per questo tempo, il gioco e' considerato chiuso
PLACES = ('Menu', 'Duello Libero', 'Storia', 'Storia Segreta', 'Tutorial', 'Esperto', 'Scalata', 'Stanze online', 'Mazzi e carte', 'Pannello')

SCHEMA = """
create table if not exists guests(ip text primary key, first integer not null, last integer not null);
create table if not exists solo(id integer primary key, at integer not null, user integer references users on delete cascade,
  ip text not null default '', mode text not null, foe text not null, winner integer not null, turns integer not null, secs integer not null);
create index if not exists s0 on solo(user, at); create index if not exists s1 on solo(ip, at);
"""

# Le partite tra due account eliminati non si mostrano: non direbbero niente.
# Una riga per partita, qualunque sia il tipo. a = chi l'ha giocata, b = avversario; winner 0 = a, 1 = b, -1 = patta
GAMES = """
select m.at at, case when json_extract(m.rules, '$.ladder') is null then 'Online' else 'Scalata' end mode, m.p0 ua, m.p1 ub, '' ip, a.username a, b.username b, m.winner winner, m.turns turns, m.secs secs
  from matches m left join users a on a.id=m.p0 left join users b on b.id=m.p1
  where m.p0 is not null or m.p1 is not null
union all select l.at, 'Scalata, bot', l.user, null, '', a.username, l.foe, case when l.result>0 then 0 when l.result<0 then 1 else -1 end, 0, 0
  from ladder_log l join users a on a.id=l.user where l.bot=1
union all select s.at, s.mode, s.user, null, s.ip, a.username, s.foe, s.winner, s.turns, s.secs
  from solo s left join users a on a.id=s.user
"""


class People:
    """Si unisce ad App di account/server.py."""

    def who(self, c, d):
        """L'utente, se la richiesta ha un accesso valido. Altrimenti None: e' un ospite."""
        if not isinstance(d.get('token'), str) or not d['token']: return None
        try: return self.user(c, d['token'][:100])
        except self.Bad: return None

    def guest(self, c, ip):
        now = int(time.time())
        c.execute('delete from guests where last<?', (now - KEEP,)); c.execute("delete from solo where ip<>'' and at<?", (now - KEEP,))
        c.execute('insert into guests values(?,?,?) on conflict(ip) do update set last=excluded.last', (ip[:45], now, now))

    def seen(self, c, d, ip):
        """Il gioco chiede i valori della Storia a ogni avvio: e' cosi' che si sa chi lo apre. Non deve mai dare errore."""
        try:
            if not self.who(c, d): self.guest(c, ip)
        except sqlite3.Error: pass

    def api_played(self, c, d, ip):
        """Una partita contro il computer, raccontata dal gioco: serve solo a guardarla, non da' punti ne' premi."""
        self.limit.hit('played' + ip, 200, 3600)
        n = [d.get(k) for k in ('winner', 'turns', 'secs')]
        n = [int(x) if isinstance(x, (int, float)) and not isinstance(x, bool) and -1 <= x <= 10**6 else None for x in n]
        foe = d.get('foe', '')
        if d.get('mode') not in MODES or None in n or n[0] not in (-1, 0, 1) or not isinstance(foe, str): raise self.Bad('Partita non valida.')
        u = self.who(c, d)
        if not u: self.guest(c, ip)
        c.execute('insert into solo(at,user,ip,mode,foe,winner,turns,secs) values(?,?,?,?,?,?,?,?)', (int(time.time()), u['id'] if u else None,
            '' if u else ip[:45], d['mode'], ''.join(x for x in foe if x.isprintable())[:40], *n))
        return {}

    def solo_dump(self, c, uid):
        return [dict(r) for r in c.execute('select at, mode, foe, winner, turns, secs from solo where user=? order by id', (uid,))]

    # ---- chi c'e' adesso: tutto in memoria, niente nel database
    def api_alive(self, c, d, ip):
        """Il gioco aperto lo ripete ogni 30 secondi (net/pulse.gd). "id" cambia a ogni avvio."""
        self.limit.hit('alive' + ip, 3000, 3600); i = d.get('id')
        if not isinstance(i, str) or not 8 <= len(i) <= 40: raise self.Bad('Richiesta non valida.')
        u = self.who(c, d); now = time.time()
        if u and u['acting']: return {}
        with self.lock:
            self.beats = {k: v for k, v in self.beats.items() if v[0] > now - ALIVE_S}
            if i in self.beats or len(self.beats) < 5000: self.beats[i] = (now, u['id'] if u else None, d['where'] if d.get('where') in PLACES else 'Menu')
        return {}

    def internal_live(self, c, d):
        """Dal server di gioco: chi cerca, chi e' a un tavolo, quanti guardano l'elenco. Vale anche per le versioni vecchie del gioco."""
        self.tables = d | {'at': time.time()}; return {}

    def api_admin_live(self, c, d, ip):
        self.admin(d); now = time.time(); t = self.tables; known = t['at'] > now - ALIVE_S
        with self.lock: beats = [v for v in self.beats.values() if v[0] > now - ALIVE_S]
        where, guests = {}, {}
        for _, uid, place in sorted(beats, key=lambda v: v[0]):   # con due dispositivi vale l'ultimo
            if uid: where[uid] = place
            else: guests[place] = guests.get(place, 0) + 1
        out = {'known': known, 'seeking': 0, 'ranked': 0, 'ranked_duels': 0, 'ranked_bots': 0, 'rooms': 0, 'room_duels': 0, 'waiting': 0, 'lobby': 0}
        if known:
            out['seeking'], out['lobby'] = len(t['seek']), int(t['lobby'])
            for uid in t['seek']: where[int(uid)] = 'Scalata: cerca un avversario'
            for x in t['tables']:
                ids = [int(k) for k in x['users']]
                if x['ladder']: out['ranked'] += len(ids); out['ranked_duels'] += 1; out['ranked_bots'] += bool(x['bot']); place = 'Scalata: contro un BOT' if x['bot'] else 'Scalata: in duello'
                elif x['playing']: out['rooms'] += len(ids); out['room_duels'] += 1; place = 'Stanza online: in duello'
                else: out['waiting'] += 1; place = 'Stanza online: aspetta'
                for k in ids: where[k] = place
        names = {r['id']: r['username'] for r in c.execute(f"select id, username from users where id in ({','.join('?' * len(where))})", list(where))}
        users = sorted(({'id': k, 'username': names[k], 'where': v} for k, v in where.items() if k in names), key=lambda x: x['username'].lower())
        return out | {'users': users, 'guests': guests, 'online': len(users) + sum(guests.values())}

    # ---- pannello amministratore
    def api_admin_people(self, c, d, ip):
        self.admin(d)
        users = [dict(r) | {'verified': bool(r['verified'])} for r in c.execute("""select u.id, u.username, u.name, u.email, u.bio, u.place, u.favorite, u.decks, (select decks from ladder where user=u.id) climb, u.verified, u.created,
            max(u.created, coalesce((select max(seen) from sessions where user=u.id and until=0),0), coalesce((select max(at) from solo where user=u.id),0),
                coalesce((select max(at) from matches where p0=u.id or p1=u.id),0)) seen,
            (select count(*) from matches where p0=u.id or p1=u.id) online,
            (select count(*) from matches where (p0=u.id and winner=0) or (p1=u.id and winner=1)) won,
            (select count(*) from solo where user=u.id) + (select count(*) from ladder_log where user=u.id and bot=1) solo,
            (select points from ladder where user=u.id) points from users u order by seen desc""")]
        bad = self.words(c)
        for u in users:
            u['rude_in'] = self.rude_fields(c, u, bad); u['rude'] = bool(u['rude_in'])
            for k in ('bio', 'place', 'favorite', 'decks', 'climb'): del u[k]   # il pannello dice dove guardare, non mostra i testi
        guests = [dict(r) for r in c.execute("""select g.ip, g.first created, g.last seen, count(s.id) solo, coalesce(sum(s.winner=0),0) won
            from guests g left join solo s on s.ip=g.ip group by g.ip order by g.last desc limit 1000""")]
        return {'users': users, 'guests': guests, 'games': c.execute(f'select count(*) n from ({GAMES})').fetchone()['n'],
            'copies': self.copies(), 'copy_failed': self.copy_failed}

    def chosen(self, c, d):
        self.admin(d)
        r = c.execute('select * from users where id=?', (int(d['user']),)).fetchone() if isinstance(d.get('user'), (int, float)) and abs(d['user']) < 2**53 else None
        if not r: raise self.Bad('Giocatore non trovato.')
        return r

    def api_admin_profile(self, c, d, ip):
        """Il profilo completo, come lo vede il suo proprietario."""
        r = self.chosen(c, d); more = c.execute('select tokens, shards, pool, decks from ladder where user=?', (r['id'],)).fetchone()
        out = {'email': r['email'], 'decks': sorted(json.loads(r['decks']))}
        if more: out |= {'tokens': more['tokens'], 'shards': more['shards'], 'cards': sum(json.loads(more['pool']).values()), 'climb_decks': sorted(json.loads(more['decks']))}
        return {'profile': self.profile_of(c, r, True) | {'private': out}}

    def api_admin_act(self, c, d, ip):
        """Impersona: un accesso a termine, che non puo' toccare password, email e dati personali (PERSONAL in server.py).
        I nomi non sono "token" e "me", cosi' il gioco non lo scambia per un accesso normale e non lo salva."""
        got = self.login_as(c, self.chosen(c, d)['id'], int(time.time()) + self.ACT_S)
        return {'as_token': got['token'], 'as_me': got['me']}

    def api_admin_delete(self, c, d, ip):
        """Elimina un account, come farebbe il giocatore da solo. Servono numero e nome: uno sbaglio non elimina un altro."""
        self.admin(d)
        if not isinstance(d.get('user'), (int, float)) or not isinstance(d.get('username'), str): raise self.Bad('Richiesta non valida.')
        if not c.execute('delete from users where id=? and username=?', (int(d['user']), d['username'])).rowcount: raise self.Bad('Giocatore non trovato.')
        return {'text': 'Account eliminato: ' + d['username']}

    def api_admin_games(self, c, d, ip):
        """Storico di tutti, di un utente ("user") o di un ospite ("guest", il suo IP). "skip" per le pagine dopo la prima."""
        self.admin(d); uid, who = d.get('user'), d.get('guest')
        skip = d.get('skip', 0); skip = max(0, min(10**6, int(skip))) if isinstance(skip, (int, float)) else 0
        where, args = '', []
        if isinstance(uid, (int, float)): where, args = 'where ua=? or ub=?', [int(uid)] * 2
        elif isinstance(who, str) and who: where, args = 'where ip=?', [who]
        rows = [dict(r) for r in c.execute(f'select * from ({GAMES}) {where} order by at desc limit ? offset ?', (*args, PAGE + 1, skip))]
        return {'games': rows[:PAGE], 'more': len(rows) > PAGE}
