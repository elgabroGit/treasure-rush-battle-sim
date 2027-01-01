"""Un finto Google per le prove: non si usa mai sulla VPS.  python account/fake_google.py 8796
/auth fa entrare subito con l'email scritta in WHO, /token da' l'identita', /browse?url= fa la parte del browser."""
import base64, http.client, json, re, sys, threading, time, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
WHO = {'email': 'nuovo@gmail.com', 'email_verified': True, 'sub': '1001'}
codes = {}

def get(url, method='GET', body=None, cookie=''):
    u = urllib.parse.urlsplit(url); h = http.client.HTTPConnection(u.netloc, timeout=10)
    h.request(method, u.path + ('?' + u.query if u.query else ''), body, {'Cookie': cookie, 'Content-Type': 'application/x-www-form-urlencoded'}); r = h.getresponse()
    return r.status, dict(r.getheaders()), r.read().decode()

def browse(url, ok='1'):
    """Dal primo indirizzo fino alla conferma. Restituisce (pagina di conferma, pagina finale)."""
    s, h, t = get(url)
    if s != 302: return t, ''
    cookie = h['Set-Cookie'].split(';')[0]; s, h, _ = get(h['Location']); s, _, ask = get(h['Location'], cookie=cookie)
    m = re.search('name="state" value="(.*?)"', ask)
    return ask, get(url.split('/api/')[0] + '/api/google_yes', 'POST', urllib.parse.urlencode({'state': m[1], 'ok': ok}), cookie)[2] if m else ''

class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def out(self, code, text, head=()):
        self.send_response(code); [self.send_header(*x) for x in head]; self.send_header('Content-Length', str(len(text.encode()))); self.end_headers(); self.wfile.write(text.encode())
    def do_GET(self):
        u = urllib.parse.urlsplit(self.path); q = dict(urllib.parse.parse_qsl(u.query))
        if u.path == '/who': WHO.update(json.loads(q['set'])); return self.out(200, '{}')
        if u.path == '/browse': return self.out(200, browse(q['url'], q.get('ok', '1'))[0])
        assert q['scope'] == 'openid email'; code = f'c{len(codes)}'; codes[code] = q
        self.out(302, '', [('Location', q['redirect_uri'] + '?' + urllib.parse.urlencode({'code': code, 'state': q['state']}))])
    def do_POST(self):
        q = dict(urllib.parse.parse_qsl(self.rfile.read(int(self.headers['Content-Length'])).decode())); a = codes.pop(q['code'], None)
        import hashlib
        if not a or q['client_secret'] != 'segreto' or base64.urlsafe_b64encode(hashlib.sha256(q['code_verifier'].encode()).digest()).rstrip(b'=').decode() != a['code_challenge']: return self.out(400, '{"error":"invalid_grant"}')
        t = {'iss': 'https://accounts.google.com', 'aud': a['client_id'], 'nonce': a['nonce'], 'exp': time.time() + 60} | WHO
        self.out(200, json.dumps({'id_token': 'x.' + base64.urlsafe_b64encode(json.dumps(t).encode()).rstrip(b'=').decode() + '.x'}))

def serve(port):
    s = ThreadingHTTPServer(('127.0.0.1', port), H); threading.Thread(target=s.serve_forever, daemon=True).start(); return s
if __name__ == '__main__':
    serve(int(sys.argv[1])); threading.Event().wait()
