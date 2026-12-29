"""Lossless compact D3D command wire; producer and consumer change together."""
def transform(s):
 def rep(a,b,n=1):
  nonlocal s
  assert s.count(a)==n,(a,s.count(a),n);s=s.replace(a,b)
 rep('} DrawCmd;','''} DrawCmd;
enum { DRAW_GPU_BYTES=offsetof(DrawCmd,data), DRAW_GPU_WIRE=(DRAW_GPU_BYTES+7u)&~7u };
_Static_assert(DRAW_GPU_BYTES==20 && sizeof(DrawCmd)==156,"DrawCmd wire layout changed");''')
 rep('DrawCmd* d = push(C_DRAW, sizeof *d);\n        memset(d, 0, sizeof *d);','DrawCmd tmp={0}; DrawCmd*d=&tmp;')
 rep('d->idx = idx ? (int32_t)((const uint8_t*)idx - (uint8_t*)ib->bits[0]) : -1;','d->idx = idx ? (int32_t)((const uint8_t*)idx - (uint8_t*)ib->bits[0]) : -1;\n        memcpy(push(C_DRAW,DRAW_GPU_BYTES),d,DRAW_GPU_BYTES);')
 rep('if (h->type != C_DRAW) continue;','if (h->type != C_DRAW || h->size < sizeof(DrawCmd)) continue;',2)
 rep('case C_DRAW: draw_((const DrawCmd*)q, h->size); break;','''case C_DRAW:
            if(h->size==DRAW_GPU_WIRE){DrawCmd d={0};memcpy(&d,q,DRAW_GPU_BYTES);draw_(&d,sizeof d);}
            else if(h->size>=sizeof(DrawCmd))draw_((const DrawCmd*)q,h->size);
            else fatal("Malformed internal draw packet");
            break;''')
 return s

def batch_state(s):
 def rep(a,b,n=1):
  nonlocal s
  assert s.count(a)==n,(a,s.count(a),n);s=s.replace(a,b)
 rep('''        case C_PATCH: {
            uint32_t off=((uint32_t*)q)[0],len=((uint32_t*)q)[1];
            memcpy((uint8_t*)&g_rst+off,q+8,len);
            if(usm_patch_raster(off,len)) g_gc_state=0;
            break;
        }''','''        case C_PATCH: {
            uint32_t n=0;
            if(h->size<4)fatal("Malformed internal state packet");
            memcpy(&n,q,4);
            if(n>128u)fatal("Malformed internal state count");
            const uint8_t* v=q+4;size_t left=h->size-4;
            for(uint32_t i=0;i<n;i++) {
                uint32_t off,len;
                if(left<8)fatal("Malformed internal state header");
                memcpy(&off,v,4);memcpy(&len,v+4,4);v+=8;left-=8;
                if(off>sizeof g_rst||len>sizeof g_rst-off||len>left)fatal("Malformed internal state span");
                memcpy((uint8_t*)&g_rst+off,v,len);v+=len;left-=len;
                if(usm_patch_raster(off,len))g_gc_state=0;
            }
            break;
        }''')
 begin=s.index('static void send_patch(uint32_t a, uint32_t b) {')
 end=s.index('static void patch_state(void) {',begin)
 s=s[:begin]+'''typedef struct {uint32_t off,len;} PatchSpan;
#define PATCH_BATCH 128u
static void send_patches(const PatchSpan* spans,unsigned n) {
    if(!n)return;
    const uint8_t*m=(const uint8_t*)g_main;
    uint32_t bytes=4;
    for(unsigned i=0;i<n;i++)bytes+=8+spans[i].len;
    uint8_t*q=push(C_PATCH,bytes);
    uint32_t count=n;memcpy(q,&count,4);q+=4;
    for(unsigned i=0;i<n;i++){
        uint32_t a=spans[i].off,len=spans[i].len;
        memcpy(q,&a,4);memcpy(q+4,&len,4);q+=8;
        memcpy(q,m+a,len);q+=len;
        memcpy((uint8_t*)&g_sent+a,m+a,len);
    }
}
static void send_patch(uint32_t a,uint32_t b){PatchSpan s={a,b-a};send_patches(&s,1);}
static void stage_patch(PatchSpan* spans,unsigned*n,uint32_t a,uint32_t b){
    spans[(*n)++]=(PatchSpan){a,b-a};
    if(*n==PATCH_BATCH){send_patches(spans,*n);*n=0;}
}
'''+s[end:]
 rep('uint32_t ra = 0, rb = 0;  /* the open run [ra, rb), empty when equal */','uint32_t ra = 0, rb = 0;  /* the open run [ra, rb), empty when equal */\n    PatchSpan spans[PATCH_BATCH]; unsigned nsp=0;')
 rep('if (ra < rb) send_patch(ra, rb);','if (ra < rb) stage_patch(spans,&nsp,ra,rb);',2)
 rep('    if (ra < rb) stage_patch(spans,&nsp,ra,rb);\n#ifdef USM_VPC','    if (ra < rb) stage_patch(spans,&nsp,ra,rb);\n    send_patches(spans,nsp);\n#ifdef USM_VPC')
 return s
