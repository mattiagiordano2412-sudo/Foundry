#pragma once
#include <stdbool.h>
/* Must run before activation. Creates fresh sibling USMFreeRoam/session-XXXXXX.
   No campaign profile/save/registry files copied. Root immutable while active. */
bool usm_free_prepare_path(const char*campaign);
const char*usm_free_prepared_path(void);
