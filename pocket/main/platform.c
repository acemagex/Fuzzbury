#include "platform.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "disk.h"
#include "draw.h"
#include "esp_heap_caps.h"
#include "esp_random.h"
#include "files.h"
#include "lauxlib.h"
#include "lualib.h"
#include "sound.h"

#define EPOCH 1767225600 // 1 January 2026 UTC, as `epoch` in core/numbers.lua
#define PAUSE 130        // Lua tidies up once its memory has grown to so many percent; its own 250 costs 60 KB more

// ---- Files, time and chance ----

// load("game.app") gives what game/app.lua gives, each time the same; nil when there is no such file.
int platform_load(lua_State *L)
{
    const char *name = luaL_checkstring(L, 1);
    lua_settop(L, 1);
    luaL_getsubtable(L, LUA_REGISTRYINDEX, "fuzzbury");
    if (lua_getfield(L, 2, name) != LUA_TNIL) return 1;
    char file[64];
    size_t size, length = snprintf(file, sizeof(file) - 9, "%s", name);
    if (length >= sizeof(file) - 9) return 0;
    for (char *c = file; *c; c++) if (*c == '.') *c = '/';
    strcpy(file + length, ".lua");
    const char *code = files_find(file, &size);
    if (!code) {
        strcpy(file + length, "/init.lua");
        code = files_find(file, &size);
    }
    if (!code) return 0;
    if (luaL_loadbufferx(L, code, size, file, "B")) return lua_error(L); // "B": it stays where it lies
    lua_call(L, 0, 1);
    lua_pushvalue(L, -1);
    lua_setfield(L, 2, name);
    return 1;
}

static int nothing(lua_State *L) { return 0; }

// Nobody sets the board's clock yet. Then it counts from 0 at each start, which is before there was a game.
static int on_now(lua_State *L)
{
    time_t now = time(NULL);
    lua_pushinteger(L, now >= EPOCH ? now - EPOCH : now);
    return 1;
}

// 24 bits, since Lua's numbers here hold no more.
static int on_random(lua_State *L)
{
    lua_pushnumber(L, (lua_Number)(esp_random() >> 8) / 16777216.0f);
    return 1;
}

static int on_say(lua_State *L)
{
    int arguments = lua_gettop(L);
    lua_getglobal(L, "string");
    lua_getfield(L, -1, "format");
    lua_insert(L, 1);
    lua_settop(L, arguments + 1);
    lua_call(L, arguments, 1);
    puts(lua_tostring(L, -1));
    return 0;
}

// ---- The disk ----

static int on_read(lua_State *L)
{
    const char *name = luaL_checkstring(L, 1);
    size_t length;
    const char *why;
    char *text = disk_read(name, &length, &why);
    if (!text) {
        lua_pushnil(L);
        lua_pushstring(L, why); // nil when there is none
        return 2;
    }
    lua_pushlstring(L, text, length);
    free(text);
    return 1;
}

static int on_write(lua_State *L)
{
    size_t length;
    const char *name = luaL_checkstring(L, 1), *text = luaL_checklstring(L, 2, &length);
    const char *why = disk_write(name, text, length);
    if (!why) {
        lua_pushboolean(L, true);
        return 1;
    }
    lua_pushnil(L);
    lua_pushstring(L, why);
    return 2;
}

static int on_kept(lua_State *L)
{
    lua_pushboolean(L, true);
    return 1;
}

// ---- Sound ----

static int on_play(lua_State *L)
{
    const char *name = luaL_checkstring(L, 1);
    if (!sound_play(name, luaL_checknumber(L, 2))) return luaL_error(L, "there is no sound %s", name);
    return 0;
}

static int on_volume(lua_State *L)
{
    static const char *const kinds[] = { "effects", "music", NULL };
    sound_volume(luaL_checkoption(L, 1, NULL, kinds), luaL_checknumber(L, 2));
    return 0;
}

// ---- Drawing ----

static uint8_t colour(lua_State *L)
{
    uint8_t c = 0;
    if (!draw_colour(luaL_checkstring(L, 1), &c)) luaL_error(L, "art/palette.txt has no colour %s", lua_tostring(L, 1));
    return c;
}
#define NUMBER(place) ((int)luaL_checkinteger(L, place))

static int on_begin(lua_State *L)
{
    draw_begin(colour(L), NUMBER(2), NUMBER(3), NUMBER(4));
    return 0;
}

static int on_finish(lua_State *L)
{
    draw_finish();
    return 0;
}

static int on_window(lua_State *L)
{
    if (lua_isnoneornil(L, 1)) draw_no_window();
    else draw_window(NUMBER(1), NUMBER(2), NUMBER(3), NUMBER(4));
    return 0;
}

static int on_frame(lua_State *L)
{
    const char *path = luaL_checkstring(L, 1);
    const char *wrong = draw_frame(path, luaL_checkstring(L, 2), NUMBER(3), NUMBER(4), NUMBER(5), NUMBER(6));
    if (wrong) return luaL_error(L, "%s: there is no such %s", path, wrong);
    return 0;
}

static int on_fill(lua_State *L)
{
    draw_fill(colour(L), NUMBER(2), NUMBER(3), NUMBER(4), NUMBER(5));
    return 0;
}

static int on_text(lua_State *L)
{
    const char *text = luaL_checkstring(L, 2);
    const char *wrong = draw_text(colour(L), text, NUMBER(3), NUMBER(4));
    if (wrong) return luaL_error(L, "%s: there is no such %s", text, wrong);
    return 0;
}

// ---- All of it ----

void platform_push(lua_State *L)
{
    static const luaL_Reg platform[] = {
        { "load", platform_load }, { "soon", nothing }, { "now", on_now }, { "random", on_random }, { "say", on_say }, { NULL, NULL },
    };
    static const luaL_Reg disk[] = { { "read", on_read }, { "write", on_write }, { "kept", on_kept }, { NULL, NULL } };
    static const luaL_Reg sound[] = { { "play", on_play }, { "volume", on_volume }, { NULL, NULL } };
    static const luaL_Reg draw[] = {
        { "begin", on_begin }, { "finish", on_finish }, { "window", on_window }, { "frame", on_frame },
        { "fill", on_fill }, { "text", on_text }, { NULL, NULL },
    };
    luaL_newlib(L, platform);
    luaL_newlib(L, disk);
    lua_setfield(L, -2, "disk");
    luaL_newlib(L, sound);
    lua_setfield(L, -2, "sound");
    luaL_newlib(L, draw);
    lua_setfield(L, -2, "draw");
    lua_newtable(L);
    lua_pushboolean(L, false); // the screen is too small for the keys of all letters
    lua_setfield(L, -2, "type");
    lua_setfield(L, -2, "can");
}

// All of Lua's memory lies outside, so that the fast one stays free for painting, sound and Wi-Fi. The setting
// CONFIG_LUA_USE_PSRAM would only put pieces of 4 KB and more there, and nearly everything is smaller.
static void *outside(void *unused, void *old, size_t old_size, size_t size)
{
    return heap_caps_realloc(old, size, MALLOC_CAP_SPIRAM); // with a size of 0 it lets go
}

lua_State *platform_open(void)
{
    lua_State *L = lua_newstate(outside, NULL, esp_random());
    assert(L);
    luaL_openlibs(L);
    lua_gc(L, LUA_GCPARAM, LUA_GCPPAUSE, PAUSE);
    lua_pushcfunction(L, platform_load); // core/ puts itself together with it
    lua_setglobal(L, "require");
    return L;
}

static int where(lua_State *L)
{
    luaL_traceback(L, L, lua_tostring(L, 1), 1);
    return 1;
}

void platform_call(lua_State *L, int arguments, int results)
{
    int at = lua_gettop(L) - arguments;
    lua_pushcfunction(L, where);
    lua_insert(L, at);
    if (lua_pcall(L, arguments, results, at)) {
        printf("LUA STOPPED: %s\n", lua_tostring(L, -1));
        abort();
    }
    lua_remove(L, at);
}
