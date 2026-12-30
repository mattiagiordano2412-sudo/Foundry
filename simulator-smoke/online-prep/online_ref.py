"""Isolated two-peer free-roam transport prototype. No game code/data or public server.
Uses a per-room 256-bit capability distributed privately/out-of-band. UDP reference is
for test/LAN; public internet deployment should use authenticated encrypted transport.
"""
from dataclasses import dataclass
import struct,hmac,math,socket,secrets,unicodedata
from collections import deque

MAGIC=b'USO2';VERSION=2;JOIN=1;POSE=2;BYE=3;CITY=1
WIRE=struct.Struct('!4sBBBB16sIII7fHBBf6f32s');TAG=16;SIZE=WIRE.size+TAG
MASK=(1<<32)-1;TTL=2.0;MAX_POS=100000.0
# IDs map only to actual owner-provided original costume packs, never packet paths.
SKINS={0:'Classic',1:'Black Suit',2:'Wrestling',3:'Arachno-Man'}
ANIM_UNKNOWN=0;ANIM_IDLE=1;ANIM_RUN=2;ANIM_AIR=3;ANIM_SWING=4;ANIM_WALL=5
VALID_ANIMS=frozenset(range(6)) # protocol enums only; actual guest animation mapping remains unverified
ZERO=(0.,0.,0.)

def newer(a,b):return b is None or 0<((a-b)&MASK)<0x80000000

def sanitize_name(s):
    if not isinstance(s,str):raise ValueError('username')
    s=unicodedata.normalize('NFC',s).strip(' ')
    if not 1<=len(s)<=20 or len(s.encode('utf-8'))>31:raise ValueError('username length')
    if not all(unicodedata.category(c)[0] in 'LN' or c in ' _-' for c in s):raise ValueError('username characters')
    if not any(unicodedata.category(c)[0] in 'LN' for c in s):raise ValueError('username empty')
    return s

@dataclass(frozen=True)
class Pose:
    x:float;y:float;z:float;qx:float;qy:float;qz:float;qw:float
    animation:int=ANIM_UNKNOWN;phase:float=0.;web_mask:int=0;left_web:tuple=ZERO;right_web:tuple=ZERO
    @property
    def position(self):return self.x,self.y,self.z
    @property
    def rotation(self):return self.qx,self.qy,self.qz,self.qw
NEUTRAL=Pose(0,0,0,0,0,0,1)

def valid_pose(p):
    if len(p.left_web)!=3 or len(p.right_web)!=3:return False
    if not all(math.isfinite(x) for x in (*p.position,*p.rotation,p.phase,*p.left_web,*p.right_web)):return False
    if max(map(abs,p.position))>MAX_POS:return False
    norm=sum(x*x for x in p.rotation)
    if not .95<=norm<=1.05 or p.animation not in VALID_ANIMS or not 0<=p.phase<=1 or p.web_mask not in range(4):return False
    for bit,web in ((1,p.left_web),(2,p.right_web)):
        if p.web_mask&bit:
            if max(map(abs,web))>MAX_POS or math.dist(web,p.position)>1000:return False
        elif tuple(web)!=ZERO:return False
    return True

@dataclass(frozen=True)
class Frame:
    kind:int;slot:int;room:bytes;seq:int;tick:int;pose:Pose=NEUTRAL;world:int=CITY;skin:int=0;username:str='Player'

def encode(f,key):
    if len(key)!=32 or len(f.room)!=16 or f.kind not in (JOIN,POSE,BYE) or f.slot not in (0,1) or f.world!=CITY or f.skin not in SKINS or not valid_pose(f.pose):raise ValueError('frame')
    if f.kind!=POSE and f.pose!=NEUTRAL:raise ValueError('control frame pose')
    name=sanitize_name(f.username).encode('utf-8')
    b=WIRE.pack(MAGIC,VERSION,f.kind,f.slot,0,f.room,f.seq&MASK,f.tick&MASK,f.world,*f.pose.position,*f.pose.rotation,f.pose.animation,f.skin,f.pose.web_mask,f.pose.phase,*f.pose.left_web,*f.pose.right_web,name)
    return b+hmac.digest(key,b,'sha256')[:TAG]

def decode(payload,key,room):
    if len(payload)!=SIZE or len(key)!=32 or len(room)!=16:return None
    b,tag=payload[:-TAG],payload[-TAG:]
    if not hmac.compare_digest(tag,hmac.digest(key,b,'sha256')[:TAG]):return None
    magic,version,kind,slot,flags,r,seq,tick,world,*tail=WIRE.unpack(b)
    if magic!=MAGIC or version!=VERSION or kind not in (JOIN,POSE,BYE) or slot not in (0,1) or flags or r!=room or world!=CITY:return None
    anim,skin,web,phase=tail[7:11];left=tuple(tail[11:14]);right=tuple(tail[14:17]);namefield=tail[17]
    if skin not in SKINS or b'\0' not in namefield:return None
    namebytes,pad=namefield.split(b'\0',1)
    if any(pad):return None
    try:
        name=namebytes.decode('utf-8','strict')
        if sanitize_name(name)!=name:return None
    except (ValueError,UnicodeError):return None
    p=Pose(*tail[:7],anim,phase,web,left,right);f=Frame(kind,slot,r,seq,tick,p,world,skin,name)
    if not valid_pose(p) or (kind!=POSE and p!=NEUTRAL):return None
    return f

class Relay:
    """One memory-only room, at most two pinned endpoints. Never forwards arbitrary bytes."""
    def __init__(self,room,key):self.room=room;self.key=key;self.members=[None,None];self.last=[None,None];self.seen=[0.,0.];self.identity=[None,None]
    def route(self,packet,addr,now):
        f=decode(packet,self.key,self.room)
        if f is None:return None
        i=f.slot;j=1-i
        if not newer(f.seq,self.last[i]):return None
        occupied=self.members[i] is not None and now-self.seen[i]<=TTL
        if occupied and (self.members[i]!=addr or self.identity[i]!=(f.username,f.skin)):return None
        if self.members[j]==addr and now-self.seen[j]<=TTL:return None
        if not occupied and f.kind!=JOIN:return None
        self.last[i]=f.seq;self.seen[i]=now
        if f.kind==BYE:self.members[i]=None;self.identity[i]=None
        else:self.members[i]=addr;self.identity[i]=(f.username,f.skin)
        peer=self.members[j]
        if peer is not None and now-self.seen[j]<=TTL:return peer,packet
        return None

class Peer:
    def __init__(self,slot,room,key,username=None,skin=0):
        self.slot=slot;self.room=room;self.key=key;self.seq=0;self.last=None;self.samples=deque(maxlen=32);self.live=False;self.joined=False;self.remote_identity=None
        self.configure(username if username is not None else f'Player {slot+1}',skin)
    def configure(self,name,skin):
        if self.joined or skin not in SKINS:raise ValueError('session skin/username')
        self.username=sanitize_name(name);self.skin=skin
    def packet(self,kind,now,pose=NEUTRAL):
        if kind==JOIN:self.joined=True
        if kind==BYE:self.joined=False
        self.seq=(self.seq+1)&MASK;return encode(Frame(kind,self.slot,self.room,self.seq,round(now*1000),pose,CITY,self.skin,self.username),self.key)
    def accept(self,packet,now):
        f=decode(packet,self.key,self.room)
        if f is None or f.slot==self.slot or not newer(f.seq,self.last):return False
        identity=(f.username,f.skin)
        if self.remote_identity is not None and self.remote_identity!=identity and f.kind!=JOIN:return False
        self.last=f.seq
        if f.kind in (JOIN,BYE):self.samples.clear();self.live=f.kind==JOIN;self.remote_identity=identity if self.live else None;return True
        # First pose may precede the peer's JOIN for a late arrival. Relay is authoritative about membership.
        self.live=True;self.remote_identity=identity
        if self.samples:
            last_t,last=self.samples[-1]
            if now<last_t:return False
            if math.dist(last.position,f.pose.position)>100 or now-last_t>TTL:self.samples.clear()
        self.samples.append((now,f.pose));return True
    def sample(self,now,delay=.12):
        if not self.live or not self.samples or now-self.samples[-1][0]>TTL:return None
        target=now-delay
        if target<=self.samples[0][0]:return self.samples[0][1]
        for (t,a),(u,b) in zip(self.samples,list(self.samples)[1:]):
            if target<=u:
                x=(target-t)/(u-t) if u>t else 1.
                return blend(a,b,x)
        return self.samples[-1][1]
    def visible_identity(self,now):return self.remote_identity if self.sample(now) is not None else None

def blend(a,b,t):
    t=max(0.,min(1.,t));q0=a.rotation;q1=b.rotation
    if sum(x*y for x,y in zip(q0,q1))<0:q1=tuple(-x for x in q1)
    mix=lambda x,y:x*(1-t)+y*t
    q=[mix(x,y) for x,y in zip(q0,q1)];n=math.sqrt(sum(x*x for x in q));q=[x/n for x in q]
    # Never invent a web line or blend two unrelated animation clips. A shared active
    # web anchor moves smoothly; attachment/detachment is a discrete timestamped event.
    discrete=a if t<1 else b
    phase=discrete.phase
    if a.animation==b.animation:
        delta=(b.phase-a.phase+.5)%1-.5;phase=(a.phase+delta*t)%1
    webs=[]
    for bit,l,r in ((1,a.left_web,b.left_web),(2,a.right_web,b.right_web)):
        if discrete.web_mask&bit:
            webs.append(tuple(mix(x,y) for x,y in zip(l,r)) if a.web_mask&bit and b.web_mask&bit else (l if t<1 else r))
        else:webs.append(ZERO)
    return Pose(*(mix(x,y) for x,y in zip(a.position,b.position)),*q,discrete.animation,phase,discrete.web_mask,*webs)


def loopback_pair():
    """No outbound network: real UDP datagrams on 127.0.0.1 only."""
    room=secrets.token_bytes(16);key=secrets.token_bytes(32);relay=Relay(room,key)
    srv=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);srv.bind(('127.0.0.1',0));srv.settimeout(1)
    clients=[]
    for _ in range(2):
        s=socket.socket(socket.AF_INET,socket.SOCK_DGRAM);s.bind(('127.0.0.1',0));s.settimeout(1);clients.append(s)
    return relay,srv,clients,[Peer(i,room,key,skin=i) for i in range(2)]
