#include "rules.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "esp_random.h"
#include "esp_timer.h"
#include "lauxlib.h"
#include "lua.h"
#include "lualib.h"
#include "texts.h" // made by CMakeLists.txt

static lua_State *lua;

// built_in(path): the text of a file of the repository that is part of this program, or nil.
static int built_in(lua_State *L)
{
    const char *path = luaL_checkstring(L, 1);
    for (int i = 0; i < sizeof(texts) / sizeof(texts[0]); i++) {
        if (!strcmp(texts[i].path, path)) {
            lua_pushstring(L, texts[i].text);
            return 1;
        }
    }
    return 0;
}

// chance(): 0 up to, but not, 1. 24 bits, since Lua's numbers here hold no more.
static int chance(lua_State *L)
{
    lua_pushnumber(L, (lua_Number)(esp_random() >> 8) / 16777216.0f);
    return 1;
}

static void check(lua_State *L, int result)
{
    if (result == LUA_OK) return;
    printf("LUA STOPPED: %s\n", lua_tostring(L, -1));
    abort();
}

// Runs one of our own files with the two functions above, and leaves what it gives on the stack.
// The @ in front tells Lua that this is the name of a file, for its error messages.
static lua_State *begin(const char *at_path)
{
    lua_State *L = luaL_newstate();
    luaL_openlibs(L);
    lua_pushcfunction(L, built_in);
    lua_pushstring(L, at_path + 1);
    lua_call(L, 1, 1);
    check(L, luaL_loadbuffer(L, lua_tostring(L, -1), lua_rawlen(L, -1), at_path));
    lua_remove(L, -2);
    lua_pushcfunction(L, built_in);
    lua_pushcfunction(L, chance);
    check(L, lua_pcall(L, 2, 1, 0));
    return L;
}

void rules_test(void)
{
#ifdef CORE_TESTS
    int64_t started = esp_timer_get_time();
    lua_State *L = begin("@pocket/main/check.lua");
    printf("TESTS %d failed, %d s\n", (int)lua_tointeger(L, -1), (int)((esp_timer_get_time() - started) / 1000000));
    lua_close(L);
#endif
}

void rules_open(void)
{
    lua = begin("@pocket/main/life.lua"); // its table stays at the bottom of the stack
}

static void call(const char *what, int32_t now, int results)
{
    lua_settop(lua, 1);
    lua_getfield(lua, 1, what);
    lua_pushinteger(lua, now);
    check(lua, lua_pcall(lua, 1, results, 0));
}

void rules_start(int32_t now) { call("start", now, 0); }
void rules_day(int32_t now) { call("day", now, 0); }

int rules_step(int32_t now)
{
    call("step", now, 1);
    return !lua_isnil(lua, -1);
}

look_t rules_look(void)
{
    look_t look;
    char *parts[] = { look.species, look.coat, look.age, look.mood };
    call("look", 0, 4);
    for (int i = 0; i < 4; i++) snprintf(parts[i], sizeof(look.mood), "%s", lua_tostring(lua, i - 4));
    return look;
}

int rules_kilobytes(void)
{
    lua_gc(lua, LUA_GCCOLLECT);
    return lua_gc(lua, LUA_GCCOUNT);
}
