import re,sys,pathlib,uuid,struct
p=pathlib.Path(sys.argv[1]);s=p.read_text(encoding='utf-8',errors='replace')
s=re.sub(r'/\*.*?\*/|//[^\n]*','',s,flags=re.S)
m=re.search(r'\bprofile_data\s*\[\s*\]\s*=\s*\{(.*?)\}',s,re.S)
assert m,'profile_data C initializer not found'
b=bytes(int(v.strip(),0) for v in m.group(1).replace('\n',' ').split(',') if v.strip());rec={};i=0
while i+2<=len(b):
 n=int.from_bytes(b[i:i+2],'little')
 if not n: assert i+2==len(b),'bad terminator';break
 assert 8<=n<=len(b)-i,'bad record length'
 f,h=struct.unpack_from('<HH',b,i+2);assert h not in rec,'duplicate handle';rec[h]=(f,b[i+6:i+n]);i+=n
else:raise AssertionError('missing terminator')
assert list(rec)==list(range(1,13)),f'wrong record handles {list(rec)}'
def u(end):return uuid.UUID(f'7D9E5F10-4C1B-4A38-91E8-68B5A10FDE{end:02X}').bytes[::-1]
assert rec[4][1]==b'\x00\x28'+u(1)
for decl,val,end,props in ((5,6,2,8),(7,8,3,16),(10,11,4,24)):
 assert rec[decl][1]==b'\x03\x28'+bytes((props,val,0))+u(end)
 assert rec[val][1]==u(end)
 assert rec[val][0]&0xff==props
for h in (9,12):assert rec[h][1]==b'\x02\x29\0\0' and rec[h][0]&0xff==0xa
print('FLAG TABLE', ' '.join(f'{h:04x}={f:04x}' for h,(f,_) in rec.items()))
missing=[h for h in (6,8,9,11,12) if not rec[h][0]&0x0400]
if missing:
 print('BLOCKED: vendor generated records lack documented AUTHENTICATION_REQUIRED flag:',[f'{h:04x}' for h in missing]);sys.exit(2)
print('PASS: expected custom service/values/CCC shape and documented auth bit on all sensitive records (not hardware proof)')
