"""Owner-operated experimental HTTPS relay. No network starts by importing this file.
Reference only; live use requires explicit opt-in, reviewed TLS, API billing and credentials.
"""
import hmac
import json
import os
import re
import sqlite3
import ssl
import uuid
from http.server import BaseHTTPRequestHandler, HTTPServer
from urllib.request import Request, build_opener, HTTPRedirectHandler

PATH = '/v1/dex-answer'
MAX_BODY = 8192
MAX_OUTPUT = 3600
UPSTREAM_LIMIT = 65536
API_ENDPOINT = 'https://api.openai.com/v1/responses'
TOKEN_RE = re.compile(r'dr1_[A-Za-z0-9_-]{43}\Z')

class Rejected(Exception):
    pass

def clean_json(data):
    def strict_pairs(pairs):
        out = {}
        for k, v in pairs:
            if k in out:
                raise Rejected('duplicate')
            out[k] = v
        return out
    return json.loads(data.decode('utf-8'), object_pairs_hook=strict_pairs)

def valid_text(s, max_bytes, max_chars=None):
    if not isinstance(s, str):
        return False
    try:
        return bool(s.strip()) and len(s.encode('utf-8')) <= max_bytes and (max_chars is None or len(s) <= max_chars) and all(ord(c) == 10 or (ord(c) >= 32 and not 127 <= ord(c) <= 159) for c in s)
    except UnicodeError:
        return False

class Ledger:
    """Persistent spend/replay ceiling; stores only random IDs, not requests or replies."""
    def __init__(self, path, limit):
        if type(limit) is not int or not 1 <= limit <= 1000:
            raise ValueError('invalid limit')
        self.db = sqlite3.connect(path, isolation_level=None)
        self.db.execute('CREATE TABLE IF NOT EXISTS claimed (id TEXT PRIMARY KEY)')
        self.limit = limit
    def claim(self, rid):
        self.db.execute('BEGIN IMMEDIATE')
        try:
            if self.db.execute('SELECT COUNT(*) FROM claimed').fetchone()[0] >= self.limit:
                self.db.execute('ROLLBACK'); return False
            self.db.execute('INSERT INTO claimed VALUES (?)', (rid,))
            self.db.execute('COMMIT'); return True
        except sqlite3.IntegrityError:
            self.db.execute('ROLLBACK'); return False
        except sqlite3.Error:
            self.db.execute('ROLLBACK'); raise
    def close(self):
        self.db.close()

class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

def openai_request(transcript, *, api_key, model, history=()):
    # Fixed endpoint, no tools, no previous response IDs, no owner conversation access.
    # The caller cannot select a model, prompt, endpoint or action via incoming JSON.
    # Input history is bounded, caller-supplied user/assistant text only;
    # no stored response IDs, Conversation objects, or role injection.
    checked=validate_history(list(history))
    messages=[]
    for pair in checked:
        messages.extend([{'role':'user','content':pair['question']},{'role':'assistant','content':pair['answer']}])
    messages.append({'role':'user','content':transcript})
    payload = {'model':model, 'input':messages if checked else transcript, 'instructions':'Rispondi in italiano con una sola frase molto breve, idealmente non oltre otto parole, destinata a una risposta vocale di pochi secondi. Non fingere di essere il Dot personale o di poter eseguire azioni esterne.', 'max_output_tokens':256, 'store':False}
    req = Request(API_ENDPOINT, data=json.dumps(payload,ensure_ascii=False).encode(), headers={'Authorization':'Bearer '+api_key,'Content-Type':'application/json','Accept':'application/json'}, method='POST')
    with build_opener(NoRedirect()).open(req, timeout=20) as response:
        if response.status != 200 or response.geturl() != API_ENDPOINT:
            raise Rejected('upstream')
        raw = response.read(UPSTREAM_LIMIT+1)
    if len(raw) > UPSTREAM_LIMIT:
        raise Rejected('upstream')
    return parse_response(clean_json(raw))

def parse_response(data):
    if not isinstance(data, dict) or data.get('status') != 'completed' or not isinstance(data.get('output'), list):
        raise Rejected('incomplete')
    texts = []
    for item in data['output']:
        if not isinstance(item, dict):
            raise Rejected('invalid upstream')
        if item.get('type') == 'reasoning':
            continue
        if item.get('type') != 'message' or item.get('role') != 'assistant' or item.get('status') != 'completed' or not isinstance(item.get('content'),list):
            raise Rejected('unexpected output')
        for part in item['content']:
            if not isinstance(part,dict) or part.get('type') != 'output_text' or not isinstance(part.get('text'),str):
                raise Rejected('unexpected content')
            texts.append(part['text'])
    answer = '\n'.join(texts).strip()
    if not valid_text(answer, MAX_OUTPUT, 900):
        raise Rejected('invalid text')
    return answer

def validate_history(history):
    if not isinstance(history,list) or len(history)>2: raise Rejected('history')
    total=0
    for pair in history:
        if not isinstance(pair,dict) or set(pair) != {'question','answer'}: raise Rejected('history')
        if not valid_text(pair['question'],2048) or not valid_text(pair['answer'],MAX_OUTPUT,900): raise Rejected('history')
        total+=len(pair['question'].encode('utf-8'))+len(pair['answer'].encode('utf-8'))
    if total>4096: raise Rejected('history')
    return history

class Application:
    def __init__(self, token, ledger, upstream, context_upstream=None):
        if not isinstance(token,str) or not TOKEN_RE.fullmatch(token):
            raise ValueError('invalid relay token')
        self.token = token; self.ledger = ledger; self.upstream = upstream; self.context_upstream=context_upstream
    def authorized(self, value):
        return isinstance(value,str) and value.isascii() and hmac.compare_digest(value, 'Bearer '+self.token)
    def handle(self, path, auth, content_type, raw):
        if path != PATH: return 404, {'error':'unavailable'}
        if not self.authorized(auth): return 401, {'error':'unauthorized'}
        if content_type != 'application/json' or len(raw)>MAX_BODY: return 400, {'error':'invalid'}
        try:
            body = clean_json(raw)
            if not isinstance(body,dict) or type(body.get('version')) is not int: raise Rejected('invalid')
            version=body['version'];history=[]
            if version==1:
                if set(body)!={'request_id','transcript','version'}:raise Rejected('invalid')
            elif version==2:
                if set(body)!={'request_id','transcript','version','history'}:raise Rejected('invalid')
                if self.context_upstream is None:return 403,{'error':'context disabled'}
                history=validate_history(body['history'])
            else:raise Rejected('invalid')
            rid = body['request_id']
            if not isinstance(rid,str) or str(uuid.UUID(rid)) != rid or uuid.UUID(rid).version != 4:
                raise Rejected('invalid')
            text = body['transcript']
            if not valid_text(text,2048): raise Rejected('invalid')
        except (ValueError,TypeError,UnicodeError,Rejected): return 400, {'error':'invalid'}
        try:
            if not self.ledger.claim(rid): return 409, {'error':'duplicate or budget'}
        except sqlite3.Error: return 503, {'error':'unavailable'}
        # Mark the ID consumed before any upstream action. No automatic retries.
        try:
            answer = self.context_upstream(text,history) if version==2 else self.upstream(text)
            if not valid_text(answer, MAX_OUTPUT, 900): raise Rejected('invalid')
        except Exception:
            return 502, {'error':'unavailable'}
        return 200, {'version':version, 'request_id':rid, 'text':answer.strip()}

def handler(app):
    class Handler(BaseHTTPRequestHandler):
        server_version = 'DexRelay'; sys_version = ''
        def log_message(self, *_): pass # no transcript, token, URL, payload or upstream logging
        def reply(self,status,data):
            raw=json.dumps(data,ensure_ascii=False,separators=(',',':')).encode('utf-8')
            self.send_response(status); self.send_header('Content-Type','application/json'); self.send_header('Cache-Control','no-store'); self.send_header('Content-Length',str(len(raw))); self.send_header('Connection','close'); self.end_headers(); self.wfile.write(raw); self.close_connection=True
        def setup(self):
            super().setup(); self.connection.settimeout(35)
        def do_POST(self):
            # Check auth and framing before reading request body.
            if self.path != PATH: self.reply(404,{'error':'unavailable'}); return
            if len(self.headers.get_all('Authorization') or []) != 1 or not app.authorized(self.headers.get('Authorization','')): self.reply(401,{'error':'unauthorized'}); return
            if self.headers.get('Transfer-Encoding') is not None or len(self.headers.get_all('Content-Length') or []) != 1: self.reply(400,{'error':'invalid'}); return
            try:
                content_length=int(self.headers.get('Content-Length',''))
                if not 0 < content_length <= MAX_BODY: raise ValueError()
                raw=self.rfile.read(content_length)
                if len(raw)!=content_length: raise ValueError()
            except (OSError,ValueError): self.reply(400,{'error':'invalid'}); return
            status,data=app.handle(self.path,self.headers.get('Authorization'),self.headers.get('Content-Type'),raw); self.reply(status,data)
        def do_GET(self): self.reply(405,{'error':'unavailable'})
    return Handler

def main():
    # Hard disabled unless the owner explicitly sets DEX_RELAY_ENABLE=1.
    if os.environ.get('DEX_RELAY_ENABLE') != '1': raise SystemExit('Relay disabled. No network started.')
    name = os.environ.get('DEX_RELAY_MODEL','')
    key = os.environ.get('OPENAI_API_KEY','')
    token = os.environ.get('DEX_RELAY_TOKEN','')
    if not name or not key or not TOKEN_RE.fullmatch(token): raise SystemExit('Owner configuration incomplete.')
    # Private ledger file; owner must choose a persistent path and a request ceiling.
    os.umask(0o077)
    ledger=Ledger(os.environ['DEX_RELAY_LEDGER'],int(os.environ['DEX_RELAY_MAX_REQUESTS']))
    try:
        ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); ctx.minimum_version=ssl.TLSVersion.TLSv1_2
        ctx.load_cert_chain(os.environ['DEX_RELAY_TLS_CERT'],os.environ['DEX_RELAY_TLS_KEY'])
        context_upstream=(lambda text,history:openai_request(text,api_key=key,model=name,history=history)) if os.environ.get('DEX_RELAY_ALLOW_CONTEXT')=='1' else None
        app=Application(token,ledger,lambda text:openai_request(text,api_key=key,model=name),context_upstream)
        # Default binds to local host only. Owner may choose a secure network bind explicitly.
        with HTTPServer((os.environ.get('DEX_RELAY_BIND','127.0.0.1'), int(os.environ.get('DEX_RELAY_PORT','8443'))),handler(app)) as server:
            server.socket=ctx.wrap_socket(server.socket,server_side=True)
            server.serve_forever()
    finally: ledger.close()

if __name__ == '__main__': main()
