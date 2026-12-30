#include "duo_link.h"
#include <arpa/inet.h>
#include <sys/socket.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#ifndef __APPLE__
#include <sys/random.h>
#include <errno.h>
#endif
static bool random16(uint8_t n[16]){
#ifdef __APPLE__
 arc4random_buf(n,16);return true;
#else
 size_t got=0;while(got<16){ssize_t a=getrandom(n+got,16-got,0);if(a<0&&errno==EINTR)continue;if(a<=0)return false;got+=a;}return true;
#endif
}
static uint32_t ip4(const uint8_t*x){return ((uint32_t)x[0]<<24)|((uint32_t)x[1]<<16)|((uint32_t)x[2]<<8)|x[3];}
static struct sockaddr_in addr(DuoEndpoint e){
 struct sockaddr_in a={0};
#ifdef __APPLE__
 a.sin_len=sizeof a;
#endif
 a.sin_family=AF_INET;a.sin_addr.s_addr=htonl(e.ipv4);a.sin_port=htons(e.port);return a;
}
static DuoEndpoint endpoint(struct sockaddr_in a){return (DuoEndpoint){ntohl(a.sin_addr.s_addr),ntohs(a.sin_port)};}
static bool equal(DuoEndpoint a,DuoEndpoint b){return a.ipv4==b.ipv4&&a.port==b.port;}
static bool send_packet(DuoLink*l,DuoEndpoint e,const void*p,size_t n){
 struct sockaddr_in a=addr(e);return sendto(l->fd,p,n,0,(void*)&a,sizeof a)==(ssize_t)n;
}
void duo_link_close(DuoLink*l){
 if(!l)return;
 if(l->opened&&l->fd>=0)close(l->fd);
 duo_pair_clear(&l->pair);l->opened=false;l->fd=-1;l->lastRetry=0;
}
bool duo_link_begin(DuoLink*l,const DuoInvite*i,unsigned role,uint16_t joinPort,uint64_t now){
 if(!l||l->opened||!duo_invite_valid(i)||role>1)return false;
 uint8_t nonce[16];if(!random16(nonce))return false;
 DuoEndpoint e={ip4(i->ip),i->port};
 if(!duo_pair_begin(&l->pair,i,role,e,nonce,now))return false;
 int fd=socket(AF_INET,SOCK_DGRAM,0);
 if(fd<0){duo_pair_clear(&l->pair);return false;}
 DuoEndpoint local={role==0?e.ipv4:(e.ipv4==0x7f000001u?0x7f000001u:0),role==0?i->port:joinPort};
 struct sockaddr_in a=addr(local);
 if(fcntl(fd,F_SETFL,O_NONBLOCK)<0||fcntl(fd,F_SETFD,FD_CLOEXEC)<0||bind(fd,(void*)&a,sizeof a)<0){close(fd);duo_pair_clear(&l->pair);return false;}
 l->fd=fd;l->opened=true;l->lastRetry=0;return true;
}
static bool received_handshake(DuoLink*l,DuoEndpoint e,const uint8_t*b,size_t n,uint64_t now){
 if(n!=DUO_PAIR_PACKET||memcmp(b,"DUP1",4))return false;
 uint8_t fresh[16],reply[88];
 if(!random16(fresh))return true;
 if(duo_pair_receive(&l->pair,e,b,n,fresh,now,reply))send_packet(l,e,reply,sizeof reply);
 return true;
}
bool duo_link_poll(DuoLink*l,uint64_t now){
 if(!l||!l->opened)return false;
 if(l->pair.pinned)return true;
 if(now>l->pair.deadline){duo_link_close(l);return false;}
 if(l->pair.role==1&&(!l->lastRetry||now-l->lastRetry>=250)){
  uint8_t b[88];if(duo_pair_retry(&l->pair,b))send_packet(l,l->pair.expected,b,sizeof b);
  l->lastRetry=now?now:1;
 }
 for(unsigned i=0;i<32&&!l->pair.pinned;i++){
  uint8_t b[1201];struct sockaddr_in a={0};socklen_t n=sizeof a;
  ssize_t size=recvfrom(l->fd,b,sizeof b,0,(void*)&a,&n);if(size<0)break;
  if(a.sin_family==AF_INET)received_handshake(l,endpoint(a),b,(size_t)size,now);
 }
 return l->pair.pinned;
}
bool duo_link_write(DuoLink*l,const void*p,size_t n){
 return l&&l->opened&&l->pair.pinned&&p&&n>0&&n<=1200&&send_packet(l,l->pair.expected,p,n);
}
int duo_link_read(DuoLink*l,void*p,size_t n,uint64_t now){
 if(!l||!l->opened||!l->pair.pinned||!p||n<1||n>1200)return -1;
 uint8_t b[1201];struct sockaddr_in a={0};socklen_t len=sizeof a;
 ssize_t size=recvfrom(l->fd,b,sizeof b,0,(void*)&a,&len);if(size<0)return -1;
 DuoEndpoint e=endpoint(a);
 if(a.sin_family!=AF_INET||!equal(e,l->pair.expected))return 0;
 // A duplicate challenge proof means the joiner missed ACK. Answer it even
 // after the host has started the game, only for the already pinned peer.
 if(received_handshake(l,e,b,(size_t)size,now))return 0;
 if((size_t)size!=n)return 0;
 memcpy(p,b,n);return 1;
}
