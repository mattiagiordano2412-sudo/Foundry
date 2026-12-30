#include "pairing.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <sys/socket.h>
#include <arpa/inet.h>
#include <sys/time.h>
static DuoEndpoint endpoint(struct sockaddr_in a){return (DuoEndpoint){ntohl(a.sin_addr.s_addr),ntohs(a.sin_port)};}
static int make(struct sockaddr_in*a){
 int fd=socket(AF_INET,SOCK_DGRAM,0);assert(fd>=0);
 struct timeval t={1,0};assert(!setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&t,sizeof t));
 *a=(struct sockaddr_in){.sin_family=AF_INET,.sin_addr.s_addr=htonl(0x7f000001u)};
#ifdef __APPLE__
 a->sin_len=sizeof *a;
#endif
 assert(!bind(fd,(void*)a,sizeof *a));socklen_t n=sizeof *a;assert(!getsockname(fd,(void*)a,&n));return fd;
}
static DuoEndpoint exchange(int from,int to,struct sockaddr_in dest,const uint8_t x[88],uint8_t y[88]){
 assert(sendto(from,x,88,0,(void*)&dest,sizeof dest)==88);
 struct sockaddr_in src={0};socklen_t len=sizeof src;
 assert(recvfrom(to,y,88,0,(void*)&src,&len)==88);assert(!memcmp(x,y,88));return endpoint(src);
}
int main(void){
 struct sockaddr_in ha,ja,sa;int h=make(&ha),j=make(&ja),spoof=make(&sa);
 DuoInvite inv={{127,0,0,1},ntohs(ha.sin_port),{0},{0}};
 for(unsigned i=0;i<16;i++)inv.room[i]=i+1;
 for(unsigned i=0;i<32;i++)inv.key[i]=i+31;
 char code[DUO_INVITE_TEXT];DuoInvite got={0};
 assert(duo_invite_encode(&inv,code)&&strlen(code)==78&&duo_invite_decode(code,&got));
 assert(!memcmp(inv.ip,got.ip,4)&&inv.port==got.port&&!memcmp(inv.room,got.room,16)&&!memcmp(inv.key,got.key,32));
 char invalid[DUO_INVITE_TEXT];strcpy(invalid,code);invalid[10]='!';assert(!duo_invite_decode(invalid,&got));
 inv.ip[0]=8;assert(!duo_invite_encode(&inv,code));inv.ip[0]=127;
 uint8_t cn[16]={1,2},hn[16]={3,4},hn2[16]={5,6};
 DuoPair host,join;assert(duo_pair_begin(&host,&inv,0,(DuoEndpoint){0},hn,100));
 assert(duo_pair_begin(&join,&inv,1,endpoint(ha),cn,100));
 uint8_t hello[88],challenge[88],proof[88],ack[88],buf[88],out[88];
 assert(duo_pair_hello(&join,hello));
 for(unsigned i=0;i<88;i++){memcpy(buf,hello,88);buf[i]^=1;assert(!duo_pair_receive(&host,endpoint(ja),buf,88,hn,101,out));}
 assert(!host.pinned&&!host.phase);
 assert(duo_pair_receive(&host,exchange(j,h,ha,hello,buf),buf,88,hn,101,challenge)&&!host.pinned);
 assert(duo_pair_receive(&host,endpoint(ja),hello,88,hn2,102,out)&&!memcmp(challenge,out,88));
 assert(!duo_pair_receive(&join,endpoint(sa),challenge,88,hn,103,out)&&!join.pinned);
 assert(duo_pair_receive(&join,exchange(h,j,ja,challenge,buf),buf,88,hn,104,proof)&&!join.pinned);
 assert(!duo_pair_receive(&host,exchange(spoof,h,ha,proof,buf),buf,88,hn,105,out)&&!host.pinned);
 assert(duo_pair_receive(&host,exchange(j,h,ha,proof,buf),buf,88,hn,106,ack)&&host.pinned&&host.expected.port==ntohs(ja.sin_port));
 assert(!duo_pair_receive(&join,exchange(h,j,ja,ack,buf),buf,88,hn,107,out)&&join.pinned);
 assert(duo_pair_receive(&host,endpoint(ja),proof,88,hn,108,out)&&!memcmp(ack,out,88)); // lost ACK retry
 DuoPair fresh;assert(duo_pair_begin(&fresh,&inv,0,(DuoEndpoint){0},hn2,300));
 assert(!duo_pair_receive(&fresh,endpoint(ja),proof,88,hn2,301,out)&&!fresh.pinned);
 assert(duo_pair_receive(&fresh,endpoint(ja),hello,88,hn2,302,out)&&!fresh.pinned);
 assert(!duo_pair_receive(&fresh,endpoint(ja),proof,88,hn2,303,out)&&!fresh.pinned);
 assert(!duo_pair_receive(&fresh,endpoint(ja),hello,88,hn2,40000,out));
 duo_pair_clear(&fresh);assert(!fresh.phase&&!fresh.pinned&&!fresh.invite.key[0]);close(h);close(j);close(spoof);
 puts("Private LAN invitation, HMAC nonce challenge/response over four actual UDP datagrams, 88 tamper rejects, spoof, prior proof, ACK retry, expiry PASS");
}
