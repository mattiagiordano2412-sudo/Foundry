"""Reflow measured original mini tutorial PanelQuad list, not inline object fields.
The actual guest PanelQuad draw at 616090 reads count+0x20, list+0x24,
child visibility+0x78 and sends child+0x14 to NGL. No game state modified."""
def transform(s):
 a=''' if(!title_mem(p,0x78))return false;
 uint32_t q=p+0x14;float l=INFINITY,r=-INFINITY,t=INFINITY,b=-INFINITY;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
   if(!isfinite(x)||!isfinite(y)||fabsf(x)>1000||fabsf(y)>1000)return false;
   l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<60||r-l>620||b-t<20||b-t>230)return false;'''
 b=''' if(!title_mem(p,0x48)||LD32(p+0x30))return false;
 uint32_t count=LD32(p+0x20),list=LD32(p+0x24);if(!count||count>32||!title_mem(list,4*count))return false;
 unsigned visible=0;float l=INFINITY,r=-INFINITY,t=INFINITY,b=-INFINITY;
 for(unsigned k=0;k<count;k++){
   uint32_t child=LD32(list+4*k);if(!title_mem(child,0x79))return false;
   if(!LD8(child+0x78))continue;
   uint32_t q=child+0x14;visible++;
   for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
     if(!isfinite(x)||!isfinite(y)||fabsf(x)>1000||fabsf(y)>1000)return false;
     l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 }
 if(!visible||r-l<60||r-l>620||b-t<20||b-t>230)return false;'''
 assert s.count(a)==1
 return s.replace(a,b,1)

