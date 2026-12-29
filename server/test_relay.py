import json
import os
import tempfile
import unittest
import uuid
from unittest.mock import patch
import relay

# Synthetic token, mock backend only. No API key, account or external calls.
TOKEN='dr1_'+'A'*43
AUTH='Bearer '+TOKEN

def req(rid=None,text='Ciao',**extra):
    return json.dumps({'version':1,'request_id':rid or str(uuid.uuid4()),'transcript':text,**extra}).encode()

class RelayTests(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory(); self.path=self.tmp.name+'/budget.sqlite'; self.ledger=relay.Ledger(self.path,2)
        self.calls=[]
        self.app=relay.Application(TOKEN,self.ledger,lambda text:self.calls.append(text) or 'Ciao Mappo')
    def tearDown(self): self.ledger.close(); self.tmp.cleanup()
    def call(self,body,auth=AUTH,path=relay.PATH,content='application/json'):
        return self.app.handle(path,auth,content,body)
    def test_exact_correlation_and_replay(self):
        rid=str(uuid.uuid4()); data=req(rid)
        self.assertEqual(self.call(data),(200,{'version':1,'request_id':rid,'text':'Ciao Mappo'}))
        self.assertEqual(self.call(data)[0],409); self.assertEqual(self.calls,['Ciao'])
    def test_auth_validation_and_no_arbitrary_inputs(self):
        for kwargs in ({'auth':'Bearer wrong'},{'path':'/other'},{'content':'text/plain'}): self.assertNotEqual(self.call(req(),**kwargs)[0],200)
        for data in (req(text='X'*2049),req(text=''),req(text='x\x00'),req(rid='bad'),req(model='alternate'),req(version=True),b'{"version":1,"version":1}',b'['): self.assertEqual(self.call(data)[0],400)
        self.assertEqual(self.calls,[])
    def test_durable_budget_replay_after_failure_and_restart(self):
        rid=str(uuid.uuid4()); data=req(rid)
        def fail(_): raise RuntimeError('mock error')
        self.app.upstream=fail
        self.assertEqual(self.call(data)[0],502); self.assertEqual(self.call(data)[0],409)
        self.ledger.close(); self.ledger=relay.Ledger(self.path,2); self.app=relay.Application(TOKEN,self.ledger,lambda text:self.calls.append(text) or 'OK')
        self.assertEqual(self.call(data)[0],409); self.assertEqual(self.call(req())[0],200); self.assertEqual(self.call(req())[0],409)
        self.assertEqual(self.calls,['Ciao'])
    def test_response_parser_strict_completed_text_only(self):
        good={'status':'completed','output':[{'type':'reasoning'},{'type':'message','role':'assistant','status':'completed','content':[{'type':'output_text','text':'OK'}]}]}
        self.assertEqual(relay.parse_response(good),'OK')
        for bad in ({'status':'incomplete','output':[]},{'status':'completed','output':[{'type':'function_call'}]},{'status':'completed','output':[{'type':'message','status':'completed','role':'assistant','content':[{'type':'refusal','refusal':'No'}]}]}):
            with self.assertRaises(relay.Rejected): relay.parse_response(bad)
    def test_upstream_request_shape_with_mock_no_network(self):
        class Response:
            status=200
            def geturl(self): return relay.API_ENDPOINT
            def __enter__(self): return self
            def __exit__(self,*_): pass
            def read(self,n): return b'{"status":"completed","output":[{"type":"message","role":"assistant","status":"completed","content":[{"type":"output_text","text":"OK"}]}]}'
        class Opener:
            def open(self, request, timeout):
                self.request=request; self.timeout=timeout; return Response()
        opener=Opener()
        with patch.object(relay,'build_opener',return_value=opener):
            self.assertEqual(relay.openai_request('Ciao',api_key='FAKE_NOT_A_KEY',model='MOCK_ONLY'),'OK')
        data=json.loads(opener.request.data)
        self.assertEqual(opener.request.full_url,relay.API_ENDPOINT); self.assertEqual(data['input'],'Ciao'); self.assertEqual(data['model'],'MOCK_ONLY'); self.assertFalse(data['store']); self.assertEqual(data['max_output_tokens'],256); self.assertNotIn('tools',data)
    def test_disabled_entry_point_never_opens_socket(self):
        with patch.dict(os.environ,{},clear=True),patch.object(relay,'HTTPServer') as server:
            with self.assertRaises(SystemExit): relay.main()
            server.assert_not_called()

    def test_context_disabled_and_bounded_opt_in(self):
        v2=lambda h: req(version=2,history=h)
        self.assertEqual(self.call(v2([]))[0],403)
        self.app.context_upstream=lambda text,h:self.calls.append((text,h)) or 'Nuova risposta'
        pair={'question':'Mi chiamo Mappo','answer':'Ciao Mappo'}
        status,body=self.call(v2([pair]));self.assertEqual(status,200);self.assertEqual(body['version'],2)
        self.assertEqual(self.calls,[('Ciao',[pair])])
        for bad in ([pair]*3,[{'question':'Ciao','answer':'OK','role':'system'}],[{'question':'x'*2048,'answer':'y'*3000}],[{'question':'a','answer':'\x00'}],{'question':'a','answer':'b'}):
            self.assertEqual(self.call(v2(bad))[0],400)
        self.assertEqual(len(self.calls),1)
    def test_context_openai_request_only_user_assistant_roles_no_store_mocked(self):
        class Response:
            status=200
            def geturl(self): return relay.API_ENDPOINT
            def __enter__(self): return self
            def __exit__(self,*_): pass
            def read(self,n): return b'{"status":"completed","output":[{"type":"message","role":"assistant","status":"completed","content":[{"type":"output_text","text":"OK"}]}]}'
        class Opener:
            def open(self, request, timeout): self.request=request;return Response()
        opener=Opener();history=[{'question':'Come mi chiamo?','answer':'Mappo'}]
        with patch.object(relay,'build_opener',return_value=opener):
            self.assertEqual(relay.openai_request('Ripetilo',api_key='FAKE_NOT_A_KEY',model='MOCK_ONLY',history=history),'OK')
        data=json.loads(opener.request.data)
        self.assertEqual(data['input'],[{'role':'user','content':'Come mi chiamo?'},{'role':'assistant','content':'Mappo'},{'role':'user','content':'Ripetilo'}]);self.assertFalse(data['store']);self.assertNotIn('previous_response_id',data);self.assertNotIn('conversation',data);self.assertNotIn('tools',data)

if __name__=='__main__': unittest.main()
