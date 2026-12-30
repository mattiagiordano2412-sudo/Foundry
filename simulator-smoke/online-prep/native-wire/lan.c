#include "lan.h"
#include <arpa/inet.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#include <fcntl.h>
void duo_close(DuoLAN*d){
 if(d->fd>=0)close(d->fd);
 volatile unsigned char *p=(volatile unsigned char*)d;
 for(size_t i=0;i<sizeof *d;i++)p[i]=0;
 d->fd=-1;
}
static bool nonzero(const uint8_t *p,size_t n){
 unsigned r=0;for(size_t i=0;i<n;i++)r|=p[i];return r!=0;
}
bool duo_open(DuoLAN*d,const char *ip,uint16_t local,uint16_t remote,unsigned slot,const uint8_t room[16],const uint8_t key[32]){
 if(!d)return false;
 *d=(DuoLAN){.fd=-1};
 if(!ip||!room||!key||!nonzero(room,16)||!nonzero(key,32)||slot>1||local<1024||remote<1024)return false;
 struct sockaddr_in addr={0},to={0};
#ifdef __APPLE__
 addr.sin_len=sizeof addr;to.sin_len=sizeof to;
#endif
 to.sin_family=addr.sin_family=AF_INET;to.sin_port=htons(remote);addr.sin_port=htons(local);
 if(inet_pton(AF_INET,ip,&to.sin_addr)!=1)return false;
 uint32_t a=ntohl(to.sin_addr.s_addr);
 if(a==0x7f000001u)addr.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
 else if((a>>24)!=10&&(a>>20)!=0xac1&&(a>>16)!=0xc0a8)return false;
 int fd=socket(AF_INET,SOCK_DGRAM,0);if(fd<0)return false;
 if(fcntl(fd,F_SETFL,O_NONBLOCK)<0||fcntl(fd,F_SETFD,FD_CLOEXEC)<0||bind(fd,(void*)&addr,sizeof addr)<0){close(fd);return false;}
 d->fd=fd;d->slot=slot;d->peer=to;memcpy(d->room,room,16);memcpy(d->key,key,32);return true;
}
bool duo_write_packet(DuoLAN*d,const void*data,size_t size){
 return d&&d->fd>=0&&data&&size&&size<=1200&&sendto(d->fd,data,size,0,(void*)&d->peer,sizeof d->peer)==(ssize_t)size;
}
int duo_read_packet(DuoLAN*d,void*data,size_t size){
 if(!d||d->fd<0||!data||!size||size>1200)return -1;
 uint8_t bytes[1201];struct sockaddr_in from={0};socklen_t len=sizeof from;
 ssize_t n=recvfrom(d->fd,bytes,size+1,0,(void*)&from,&len);
 if(n<0)return -1;
 if(n!=(ssize_t)size||from.sin_addr.s_addr!=d->peer.sin_addr.s_addr||from.sin_port!=d->peer.sin_port)return 0;
 memcpy(data,bytes,size);return 1;
}
bool duo_send(DuoLAN*d,const USO2Frame*f){
 uint8_t pkt[USO2_SIZE];
 return d&&f&&f->slot==d->slot&&!memcmp(d->room,f->room,16)&&uso2_encode(f,d->key,pkt)&&duo_write_packet(d,pkt,sizeof pkt);
}
bool duo_receive(DuoLAN*d,USO2Frame*out){
 if(!d||!out)return false;
 for(int i=0;i<32;i++){
  uint8_t b[USO2_SIZE];USO2Frame f;
  int result=duo_read_packet(d,b,sizeof b);if(result<0)return false;
  if(!result||!uso2_decode(b,sizeof b,d->key,d->room,&f)||f.slot!=1-d->slot)continue;
  int32_t delta=(int32_t)(f.seq-d->highest);
  if(!d->bitmap||delta>0){
   d->bitmap=!d->bitmap||delta>=64?1:(d->bitmap<<delta)|1;
   d->highest=f.seq;
  }else{
   if(delta<=-64||(d->bitmap&(1ull<<(-delta))))continue;
   d->bitmap|=1ull<<(-delta);
  }
  *out=f;return true;
 }
 return false;
}
