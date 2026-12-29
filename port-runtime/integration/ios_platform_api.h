#pragma once
#include <stdbool.h>
#include <stdint.h>
// App-owned directories only. Caller must import and validate the user's exact executable and resource folder.
bool usm_ios_game_start(const char *gameDir,const char *saveDir,int width,int height);
void usm_ios_game_set_active(bool active,float refresh);
void usm_ios_session_end(const char *reason); // UI callback, must copy reason before asynchronous use
