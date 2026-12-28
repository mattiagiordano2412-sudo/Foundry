#!/usr/bin/env python3
"""Generate immutable golden fixtures using original C codec; no credentials."""
import ctypes as C, subprocess, tempfile, pathlib, random, json, struct, os
root=pathlib.Path(__file__).resolve().parents[1]
source=root.parent/'core_r7'/'dexlink.c'
with tempfile.TemporaryDirectory() as td:
    path=pathlib.Path(td)/'dexlink.so'
    subprocess.run(['gcc','-std=c11','-shared','-fPIC','-O2',str(source),'-o',str(path)],check=True)
    codec=C.CDLL(str(path))
    codec.dexlink_encode.argtypes=[C.POINTER(C.c_int16),C.POINTER(C.c_uint8)]; codec.dexlink_encode.restype=None
    codec.dexlink_decode.argtypes=[C.POINTER(C.c_uint8),C.c_size_t,C.POINTER(C.c_int16)]; codec.dexlink_decode.restype=C.c_bool
    codec.dexlink_pack.argtypes=[C.c_int,C.c_uint16,C.c_uint16,C.POINTER(C.c_uint8),C.c_uint8,C.POINTER(C.c_uint8),C.c_size_t];codec.dexlink_pack.restype=C.c_size_t
    rng=random.Random(114)
    inputs=[[0]*80,[-32768]*80,[32767]*80,[32767 if i%2 else -32768 for i in range(80)], [int(-32768+i*65535/79) for i in range(80)], [(-i if i%2 else i) for i in range(80)]]
    inputs += [[rng.randint(-32768,32767) for _ in range(80)] for _ in range(80)]
    inputs += [[rng.randint(-30,30) for _ in range(80)] for _ in range(20)]
    vectors=[];packets=[]
    for i,pcm in enumerate(inputs):
        cpcm=(C.c_int16*80)(*pcm); out=(C.c_uint8*44)(); decoded=(C.c_int16*80)()
        codec.dexlink_encode(cpcm,out);assert codec.dexlink_decode(out,44,decoded)
        vectors.append({'pcm':struct.pack('<80h',*pcm).hex(),'adpcm':bytes(out).hex(),'decoded':struct.pack('<80h',*decoded).hex()})
        kind=2 if i%2 else 6; sess=1+i; seq=65535 if i%3==0 else i
        p=(C.c_uint8*64)();n=codec.dexlink_pack(kind,sess,seq,out,44,p,64);assert n==54
        packets.append({'kind':kind,'session':sess,'sequence':seq,'payload':bytes(out).hex(),'packet':bytes(p[:n]).hex()})
    for kind in (1,3,4,5):
        data=b'\x02\xa5' if kind==5 else b''; b=(C.c_uint8*len(data)).from_buffer_copy(data);out=(C.c_uint8*64)()
        n=codec.dexlink_pack(kind,0xfffe,0xffff,b,len(data),out,64);assert n==len(data)+10
        packets.append({'kind':kind,'session':0xfffe,'sequence':0xffff,'payload':data.hex(),'packet':bytes(out[:n]).hex()})
    fixtures={'audio':vectors,'packets':packets}
    target=root/'Tests'/'DexLinkTests'/'Fixtures'/'c_vectors.json'
    target.write_text(json.dumps(fixtures,sort_keys=True,separators=(',',':'))+'\n')
    print(f'C golden fixtures: {len(vectors)} audio + {len(packets)} packet encodings -> {target.name}')
