#pragma once
#include "pairing.h"
typedef struct {int fd;DuoPair pair;uint64_t lastRetry;bool opened;} DuoLink;
bool duo_link_begin(DuoLink*,const DuoInvite*,unsigned role,uint16_t joinPort,uint64_t now);
bool duo_link_poll(DuoLink*,uint64_t now);
bool duo_link_write(DuoLink*,const void*,size_t);
int duo_link_read(DuoLink*,void*,size_t,uint64_t now);
void duo_link_close(DuoLink*);
