// Makes the list in game/platform.lua for Lua, out of files.c, disk.c, sound.c and draw.c.
#pragma once
#include "lua.h"

lua_State *platform_open(void);            // a new Lua
int platform_load(lua_State *L);           // `load`, for Lua
void platform_push(lua_State *L);          // the list, onto Lua's stack
void platform_call(lua_State *L, int arguments, int results); // as lua_call; an error is told, and ends the program
