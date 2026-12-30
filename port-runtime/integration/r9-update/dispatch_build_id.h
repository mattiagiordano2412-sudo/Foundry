#pragma once
#include <stdint.h>
#include <stdbool.h>
/* Exact owner executable identity computed locally before parsing modules. No owner data in public source. */
void usm_dispatch_set_build_id(const uint8_t hash[32]);
const uint8_t *usm_dispatch_build_id(void);
