"""Private source-only CTN1/CTN2 encoder. Never writes or opens original assets for mutation."""
import hashlib,struct,pathlib,re
MAX_PACK=64*1024*1024
MAX_OUTPUT=512*1024*1024
MAX_BASE=1024*1024*1024
MAX_OPS=16384
BLOCK=65536
MOVIE_STEMS=("ATVI spin logo 640 none","beenox_short","S08_ClTr_IGC2","S01_FaPr_IGC1","S13_FnBt_IGC1","S13_FnBt_IGC2","V08_ElFn_IGC1","Treyarch_USM_logo","mlogonosound","V09_IGC1_03and4","V08_ElFn_IGC3")
def movie_path(p):
    return p in {f"Data/movies/pc/{stem}.{ext}" for stem in MOVIE_STEMS for ext in ("dat","mp4")}
def path_ok(p):
    if movie_path(p):return True
    return len(p)<=191 and all(x and x[0]!='.' and x[-1]!='.' and re.fullmatch(r'[A-Za-z0-9_.-]+',x) for x in p.split('/')) and (
      p.startswith('Data/packs/pc/') and p.endswith('.PCPACK') or
      p.startswith('Data/packs/') and p.endswith(('.dat','.PAK')) or
      p.startswith('Data/Sound/pc/') and p.endswith('.WBK'))
def digest(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for b in iter(lambda:f.read(BLOCK),b''):h.update(b)
    return h.digest()
def forbidden(p):
    m=(b'MZ',b'#!',b'\x7fELF',b'\xcf\xfa\xed\xfe',b'\xce\xfa\xed\xfe',b'\xfe\xed\xfa\xcf',b'\xfe\xed\xfa\xce',b'\xca\xfe\xba\xbe',b'\xca\xfe\xba\xbf',b'\xbe\xba\xfe\xca',b'\xbf\xba\xfe\xca')
    with p.open('rb') as f:return f.read(4).startswith(m)
def append_op(ops,kind,off,n):
    if not n:return
    if ops and ops[-1][0]==kind and ops[-1][1]+ops[-1][2]==off:
        k,o,z=ops[-1];ops[-1]=k,o,z+n
    else:ops.append((kind,off,n))
def aligned(base,repl,bs,rs):
    ops=[]
    with base.open('rb') as a,repl.open('rb') as b:
        for pos in range(0,rs,BLOCK):
            q=b.read(BLOCK);p=a.read(len(q));append_op(ops,1 if p==q else 2,pos,len(q))
    return ops
def edges(base,repl,bs,rs):
    top=0;limit=min(bs,rs)
    with base.open('rb') as a,repl.open('rb') as b:
        while top<limit:
            n=min(BLOCK,limit-top);x=a.read(n);y=b.read(n)
            if x!=y:
                top+=next(i for i,(u,v) in enumerate(zip(x,y)) if u!=v);break
            top+=n
        bot=0
        while bot<limit-top:
            n=min(BLOCK,limit-top-bot);a.seek(bs-bot-n);b.seek(rs-bot-n);x=a.read(n);y=b.read(n)
            if x!=y:
                bot+=next(i for i,(u,v) in enumerate(zip(reversed(x),reversed(y))) if u!=v);break
            bot+=n
    ops=[];append_op(ops,1,0,top);append_op(ops,2,top,rs-top-bot);append_op(ops,1,bs-bot,bot);return ops
def cost(ops):return 12*len(ops)+sum(z for k,o,z in ops if k==2)
def delta_data(base,repl,bs,rs):
    choices=[x for x in (aligned(base,repl,bs,rs),edges(base,repl,bs,rs)) if len(x)<=MAX_OPS]
    if not choices:raise ValueError('too many operations')
    ops=min(choices,key=cost)
    if cost(ops)>MAX_PACK:raise ValueError('delta exceeds 64 MiB')
    out=bytearray()
    with repl.open('rb') as f:
        for kind,off,n in ops:
            out+=struct.pack('<III',kind,n,off if kind==1 else 0)
            if kind==2:
                f.seek(off);data=f.read(n)
                if len(data)!=n:raise ValueError('replacement changed during encode')
                out+=data
    return bytes(out),len(ops)
def namespace_ok(p):
    return bool(re.fullmatch(r'Data/packs/pc/DEXUSR_(?:MISSION|MAP|UI|ASSET)_[A-Z0-9_]{1,64}\.PCPACK',p) or
      re.fullmatch(r'Data/packs/DEXUSR_(?:UI|ASSET)_[A-Z0-9_]{1,64}\.dat',p) or
      re.fullmatch(r'Data/packs/DEXUSR_ASSET_[A-Z0-9_]{1,64}\.PAK',p) or
      re.fullmatch(r'Data/Sound/pc/(?:STREAMS/)?DEXUSR_ASSET_[A-Z0-9_]{1,64}\.WBK',p))
def encode_content(base_root,entries):
    """Legacy string replace; {replacement,delta}; new {add:path}; explicit {disable:true}."""
    base_root=pathlib.Path(base_root)
    if base_root.is_symlink() or not base_root.is_dir():raise ValueError('invalid base root')
    if not 1<=len(entries)<=32 or len({p.lower() for p in entries})!=len(entries):raise ValueError('invalid entry count or duplicate')
    v3=any(movie_path(p) for p in entries) or any(isinstance(r,dict) and ('add' in r or 'disable' in r) for r in entries.values())
    v2=v3 or any(isinstance(r,dict) for r in entries.values())
    out=bytearray((b'CTN3' if v3 else b'CTN2' if v2 else b'CTN1')+struct.pack('<I',len(entries)))
    base_total=output_total=ops_total=0
    for p,r in sorted(entries.items()):
        if not path_ok(p): raise ValueError(p)
        original=base_root
        for part in p.split('/'):
            original=original/part
            if original.is_symlink(): raise ValueError('base symlink')
        kind=0
        if isinstance(r,dict):
            if set(r)=={'add'}:kind=2;replacement=pathlib.Path(r['add'])
            elif set(r)=={'disable'} and r['disable'] is True:kind=3;replacement=None
            elif set(r)=={'replacement','delta'} and type(r['delta']) is bool:kind=int(r['delta']);replacement=pathlib.Path(r['replacement'])
            else:raise ValueError('invalid entry spec')
        else:replacement=pathlib.Path(r)
        if movie_path(p) and kind>=2:raise ValueError("movie replacement only")
        if kind>=2:
            if not namespace_ok(p) or not original.parent.is_dir() or any(x.name.lower()==original.name.lower() for x in original.parent.iterdir()):raise ValueError('new namespace path already exists or missing parent')
            bs=0;original_digest=b'\0'*32
        else:
            if not original.is_file():raise ValueError('missing original')
            bs=original.stat().st_size;original_digest=digest(original)
        if kind==3:rs=0;b=b'';ops=0;result_digest=b'\0'*32
        else:
            if replacement.is_symlink() or not replacement.is_file():raise ValueError('missing/nonregular replacement')
            rs=replacement.stat().st_size
            if not rs or forbidden(replacement):raise ValueError('invalid asset size/magic')
            result_digest=digest(replacement) if v2 else None
            if kind==1:b,ops=delta_data(original,replacement,bs,rs)
            else:
                if rs>MAX_PACK:raise ValueError('full asset exceeds patch cap')
                b=replacement.read_bytes();ops=0
        base_total+=bs;output_total+=rs;ops_total+=ops
        if base_total>MAX_BASE or output_total>MAX_OUTPUT or len(out)+84+len(p)+len(b)>MAX_PACK or ops_total>65536:raise ValueError('pack exceeds limits')
        if v2:out+=struct.pack('<IIIII',len(p),rs,len(b),kind,ops)+original_digest+result_digest
        else:out+=struct.pack('<II',len(p),rs)+original_digest
        out+=p.encode('ascii')+b
    return bytes(out)
