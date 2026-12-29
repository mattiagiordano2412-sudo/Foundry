#include "p114_ramkey.h"
void p114_wipe(void*v,size_t n){volatile uint8_t*p=v;while(n--)*p++=0;}
