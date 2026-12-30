// The rules of core/, in Lua. This is all that the rest of the player knows of them.
#pragma once
#include <stdint.h>

void rules_test(void);              // runs tests/core/ on this Lua
void rules_open(void);
void rules_start(int32_t now);      // a new pet; `now` is seconds since 1 January 2026
void rules_day(int32_t now);        // a day in its life, all at once, told in the log
int rules_step(int32_t now);        // time goes by; 1 when the pet starts an idle moment
int rules_kilobytes(void);          // what Lua holds
