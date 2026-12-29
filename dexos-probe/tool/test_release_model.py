"""Independent request-state oracle. No actual SDK or network."""
class Probe:
 def __init__(self): self.epoch=1;self.id='test';self.verified=True;self.ticket=0;self.active=None;self.sent=False;self.calls=0;self.blocked=None;self.out=[]
 def begin(self,consent,identity):
  if not consent:return 'consentRequired'
  if not self.verified or identity!=self.id:return 'stale'
  if self.active or self.blocked==self.epoch:return 'blocked'
  self.ticket+=1;self.active=(self.ticket,self.epoch);self.sent=False;return self.active
 def finish(self,t,out):
  if t==self.active:self.active=None;self.sent=False;self.out.append(out)
 def soft(self,t,version,error=0):
  if t!=self.active or self.sent:return
  if self.epoch!=t[1] or not self.verified:self.finish(t,'stale');return
  if version!='MOY-7114-2.0.4' or error:self.finish(t,'firmwareUnconfirmed');return
  self.sent=True;self.calls+=1
 def release(self,t,info,error=0):
  if t!=self.active or not self.sent:return
  self.finish(t,'sdkError' if error else 'releaseReturned' if info else 'noReleaseReturned')
 def timeout(self,t):
  if t==self.active:self.blocked=t[1];self.finish(t,'timeout')
 def disconnect(self):
  self.verified=False;self.epoch+=1;self.blocked=None
  if self.active:self.finish(self.active,'stale')
p=Probe();assert p.begin(False,'test')=='consentRequired' and p.calls==0;assert p.begin(True,'wrong')=='stale';a=p.begin(True,'test');assert p.begin(True,'test')=='blocked';p.soft(a,'wrong');assert p.calls==0 and p.out==['firmwareUnconfirmed'];b=p.begin(True,'test');p.soft(b,'MOY-7114-2.0.4',1);assert p.calls==0; c=p.begin(True,'test');p.soft(c,'MOY-7114-2.0.4');p.soft(c,'MOY-7114-2.0.4');assert p.calls==1;p.release(c,None,1);assert p.out[-1]=='sdkError';d=p.begin(True,'test');p.soft(d,'MOY-7114-2.0.4');p.release(d,None);assert p.out[-1]=='noReleaseReturned';e=p.begin(True,'test');p.soft(e,'MOY-7114-2.0.4');p.timeout(e);p.release(e,True);assert p.out[-1]=='timeout';assert p.begin(True,'test')=='blocked';p.disconnect();assert p.begin(True,'test')=='stale';p.verified=True;f=p.begin(True,'test');p.release(e,True);assert p.active==f;p.soft(f,'MOY-7114-2.0.4');p.disconnect();p.release(f,True);assert p.out[-1]=='stale';p.verified=True;g=p.begin(True,'test');p.soft(g,'MOY-7114-2.0.4');p.release(g,True);assert p.out[-1]=='releaseReturned';print('14 independent assertions PASS; model only')
