#include "panel_scope.h"
#include <assert.h>
#include <stdio.h>
#define EL(r,v,t,m,c,h,w,me,l,mi,mo,d,cu,he,x,y,z,b) panel_scope_ok(r,v,t,m,c,h,w,me,l,mi,mo,d,cu,he,x,y,z,b)
int main(void){
 int count=0;
 for(unsigned b=0;b<256;b++){
 bool expected=b==0;
 assert(EL(0x73a195,0x8aa32c,0,24,1,0,!(b&1),b&2,b&4,b&8,b&16,!(b&32),b&64,!(b&128),-1,-.968104,-.580914,1)==expected);count++;
 }
 assert(!EL(0x741d2d,0x8aa32c,0,24,1,0,1,0,0,0,0,1,0,1,-1,-.968104,-.580914,1));
 assert(!EL(0x73a195,0xdead,0,24,1,0,1,0,0,0,0,1,0,1,-1,-.968104,-.580914,1));
 assert(!EL(0x73a195,0x8aa32c,1,24,1,0,1,0,0,0,0,1,0,1,-1,-.968104,-.580914,1));
 assert(!EL(0x73a195,0x8aa32c,0,25,1,0,1,0,0,0,0,1,0,1,-1,-.968104,-.580914,1));
 assert(!EL(0x73a195,0x8aa32c,0,24,0,0,1,0,0,0,0,1,0,1,-1,-.968104,-.580914,1));
 assert(!EL(0x73a195,0x8aa32c,0,24,1,1,1,0,0,0,0,1,0,1,-1,-.968104,-.580914,1));
 assert(!EL(0x73a195,0x8aa32c,0,24,1,0,1,0,0,0,0,1,0,1,-1,-.968104,1,1));
 assert(!EL(0x73a195,0x8aa32c,0,24,1,0,1,0,0,0,0,1,0,1,-1,NAN,-.580914,1));
 assert(panel_dead_mark(170008785+1,1,1283,0));assert(!panel_dead_mark(170008785+1,1,1283,1));assert(!panel_dead_mark(170008785+1,1,5000001,0));assert(!panel_dead_mark(400000001,1,1283,0));
 const unsigned lens[]={13,17,12,15,17};const uint32_t hashes[]={0xdc958bce,0xf269cd7e,0x7fe1cf59,0x801ecabc,0xd57aaa6d};
 for(unsigned i=0;i<5;i++){assert(panel_sense_header_hash(lens[i],hashes[i]));assert(!panel_sense_header_hash(lens[i]+1,hashes[i]));assert(!panel_sense_header_hash(lens[i],hashes[i]^1));count+=3;}
 assert(panel_default_camera(0x741c50,0x1234,0x1234,0x1234));assert(!panel_default_camera(0x741c51,0x1234,0x1234,0x1234));assert(!panel_default_camera(0x741c50,0,0,0));assert(!panel_default_camera(0x741c50,0x1234,0x1234,0x1235));assert(!panel_default_camera(0x741c50,0x1234,0x1235,0x1234));count+=5;
 assert(panel_follow_rect(-1,-.874668,-.292644,1));assert(!panel_follow_rect(-1,-.968104,-.580914,1));assert(!panel_follow_rect(-1,-.874668,-.292644,0));assert(!panel_follow_rect(-1,NAN,-.292644,1));count+=4;
 for(unsigned b=0;b<64;b++){assert(panel_follow_context((b&1)?99:10000,100,(b&2)?0:1,1,(b&4)?0:2,2,(b&8)?0:3,3,!(b&16))==((b&31)==0));count++;}
 assert(!panel_follow_context(30000000101ull,100,1,1,2,2,3,3,true));count++;
 assert(!panel_session_retire(200,100,0,3,0,2,-1));assert(!panel_session_retire(200,100,3,3,2,2,3));assert(panel_session_retire(200,100,4,3,2,2,3));assert(panel_session_retire(200,100,3,3,4,2,3));assert(panel_session_retire(200,100,3,3,2,2,2));assert(panel_session_retire(30000000101ull,100,3,3,2,2,3));assert(panel_session_retire(99,100,3,3,2,2,3));count+=7;
 printf("panel scope: %d checks passed\n",count+12);
}
