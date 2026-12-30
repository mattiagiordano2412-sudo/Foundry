#pragma once
#include "uso2_wire.h"
#include <netinet/in.h>
/* Peer address and room key are provisioned out of band for one match.
   Initialize once on the network thread, destroy before reuse. */
typedef struct {
 int fd;
 struct sockaddr_in peer;
 uint8_t room[16],key[32];
 uint8_t slot;
 uint32_t highest;
 uint64_t bitmap;
} DuoLAN;
bool duo_open(DuoLAN*,const char *ip,uint16_t local_port,uint16_t remote_port,unsigned slot,const uint8_t room[16],const uint8_t key[32]);
void duo_close(DuoLAN*);
bool duo_send(DuoLAN*,const USO2Frame*);
bool duo_receive(DuoLAN*,USO2Frame*);
int duo_read_packet(DuoLAN*,void*,size_t);
bool duo_write_packet(DuoLAN*,const void*,size_t);
