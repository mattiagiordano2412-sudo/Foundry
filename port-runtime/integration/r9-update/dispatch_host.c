#include "dispatch_guest.h"
#include "android_heap.h"
bool dispatch_guest_span(uint32_t a,uint32_t n){return a&&n&&a<0x80000000u&&n<=0x80000000u-a&&usm_heap_contains((const void*)RC_P(a))&&usm_heap_contains((const void*)RC_P(a+n-1));}
