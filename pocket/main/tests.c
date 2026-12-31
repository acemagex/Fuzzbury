#include "tests.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include "draw.h"
#include "emulator.h"
#include "esp_heap_caps.h"
#include "esp_timer.h"
#include "files.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "lauxlib.h"
#include "platform.h"
#include "sound.h"

// text("core/pet.lua"): a file that the tests of core/ load themselves, or nil.
static int on_text(lua_State *L)
{
    char name[64];
    size_t size;
    snprintf(name, sizeof(name), "text/%s", luaL_checkstring(L, 1));
    const char *text = files_find(name, &size);
    if (!text) return 0;
    lua_pushlstring(L, text, size);
    return 1;
}

// size(w, h): from here on the screen has this size.
static int on_size(lua_State *L)
{
    static int w, h;
    if (w == luaL_checkinteger(L, 1) && h == luaL_checkinteger(L, 2)) return 0;
    w = lua_tointeger(L, 1), h = lua_tointeger(L, 2);
    emulator_size(w, h);
    draw_open(w, h);
    return 0;
}

// see(x, y): red, green and blue of a pixel on the screen, from 0 to 255.
static int on_see(lua_State *L)
{
    uint16_t c = emulator_pixel(luaL_checkinteger(L, 1), luaL_checkinteger(L, 2));
    lua_pushinteger(L, ((c >> 11) * 255 + 15) / 31);
    lua_pushinteger(L, ((c >> 5 & 63) * 255 + 31) / 63);
    lua_pushinteger(L, ((c & 31) * 255 + 15) / 31);
    return 3;
}

static int on_picture(lua_State *L)
{
    emulator_print(luaL_checkstring(L, 1));
    return 0;
}

// heard(name, again): what comes to the speaker now is the sound of this file and nothing else, sample for sample. Then
// there is silence, or with `again` its beginning once more. Gives how many seconds it takes.
static int on_heard(lua_State *L)
{
    char file[48];
    size_t size;
    const char *name = luaL_checkstring(L, 1);
    bool again = lua_toboolean(L, 2);
    snprintf(file, sizeof(file), "sounds/%s.wav", name);
    const uint8_t *wav = files_find(file, &size);
    if (!wav) return luaL_error(L, "there is no file for %s", name);
    const int16_t *samples = (const int16_t *)(wav + 44);
    int count = (size - 44) / 2, loudest = 0, made = 0;
    double step = floor(*(const uint32_t *)(wav + 24) * 65536.0 / 22050) / 65536, length = count / step;
    int16_t piece[256];
    while (made < length + (again ? 22050 : 0)) {
        if (!sound_mix(piece, 256)) return luaL_error(L, "%s ends after %d samples", name, made);
        for (int i = 0; i < 256; i++, made++) {
            double at = made * step;
            if (at >= count && !again) {
                if (piece[i]) return luaL_error(L, "%s goes on after its end", name);
                continue;
            }
            int here = (int)at % count, next = here + 1 < count ? samples[here + 1] : again ? samples[0] : 0;
            double wanted = samples[here] + (next - samples[here]) * (at - floor(at));
            if (fabs(piece[i] - wanted) > 1.01) return luaL_error(L, "%s: sample %d is %d", name, made, piece[i]);
            if (abs(piece[i]) > loudest) loudest = abs(piece[i]);
        }
    }
    if (!again && sound_mix(piece, 256)) return luaL_error(L, "%s never ends", name);
    if (loudest < 1000) return luaL_error(L, "%s is as good as silent", name);
    lua_pushnumber(L, length / 22050);
    return 1;
}

// quiet(): all that was begun has sounded.
static int on_quiet(lua_State *L)
{
    int16_t piece[256];
    while (sound_mix(piece, 256)) {}
    return 0;
}

static int on_memory(lua_State *L)
{
    printf("MEMORY %s: Lua %d KB, inside %u KB free, at least %u, outside %u KB free, at least %u, stack at least %u bytes free\n",
           luaL_checkstring(L, 1), lua_gc(L, LUA_GCCOUNT),
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT) / 1024,
           (unsigned)heap_caps_get_minimum_free_size(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT) / 1024,
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_SPIRAM) / 1024, (unsigned)heap_caps_get_minimum_free_size(MALLOC_CAP_SPIRAM) / 1024,
           (unsigned)uxTaskGetStackHighWaterMark(NULL));
    return 0;
}

static int on_clock(lua_State *L)
{
    lua_pushinteger(L, esp_timer_get_time() / 1000000);
    return 1;
}

void tests_run(const board_t *board)
{
    static const luaL_Reg lab[] = {
        { "text", on_text }, { "size", on_size }, { "see", on_see }, { "picture", on_picture }, { "heard", on_heard },
        { "quiet", on_quiet }, { "memory", on_memory }, { "clock", on_clock }, { NULL, NULL },
    };
    lua_State *L = platform_open();
    lua_pushcfunction(L, platform_load);
    lua_pushstring(L, "pocket.tests");
    platform_call(L, 1, 1);
    platform_push(L);
    luaL_newlib(L, lab);
    lua_pushstring(L, board->name);
    lua_setfield(L, -2, "board");
    platform_call(L, 2, 0);
    puts("TESTS over");
}
