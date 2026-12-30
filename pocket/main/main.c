// The player for pocket boards. The game is the same as everywhere, in game/; this hands it the board's part of
// the list in game/platform.lua, and tells it of the finger and of the time.
#include <stdio.h>
#include "disk.h"
#include "draw.h"
#include "esp_heap_caps.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "lauxlib.h"
#include "parts.h"
#include "platform.h"
#include "sound.h"
#ifdef TESTS
#include "tests.h"
#endif

static void memory(const char *when)
{
    printf("MEMORY %s: %u inside, %u outside free\n", when,
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT),
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_SPIRAM));
}

#ifndef TESTS
static lua_State *L; // the game's own table is always the first thing on its stack

static void tell_place(const char *what, int x, int y)
{
    lua_getfield(L, 1, what);
    lua_pushinteger(L, x);
    lua_pushinteger(L, y);
    platform_call(L, 2, 0);
}

static void start(const board_t *board)
{
    L = platform_open();
    lua_pushcfunction(L, platform_load);
    lua_pushstring(L, "game.app");
    platform_call(L, 1, 1);
    platform_push(L);
    platform_call(L, 1, 1);

    lua_getfield(L, 1, "resize");
    lua_pushinteger(L, board->w);
    lua_pushinteger(L, board->h);
    lua_pushnil(L); // the whole screen is free
    lua_createtable(L, 0, 2);
    lua_pushinteger(L, board->finger);
    lua_setfield(L, -2, "finger");
    lua_pushinteger(L, board->corner);
    lua_setfield(L, -2, "corner");
    platform_call(L, 4, 0);
}

static bool lively(void)
{
    lua_getfield(L, 1, "lively");
    platform_call(L, 0, 1);
    bool is = lua_toboolean(L, -1);
    lua_pop(L, 1);
    return is;
}

static void play(void)
{
    int64_t last = esp_timer_get_time(), drawn = -1;
    bool down = false;
    int x = 0, y = 0;
    for (;;) {
        int new_x = x, new_y = y;
        bool now_down = touch_read(&new_x, &new_y);
        if (now_down && !down) tell_place("press", new_x, new_y);
        else if (now_down && (new_x != x || new_y != y)) tell_place("move", new_x, new_y);
        else if (!now_down && down) tell_place("release", x, y);
        down = now_down, x = new_x, y = new_y;

        int64_t now = esp_timer_get_time();
        float seconds = (now - last) / 1e6f;
        last = now;
        lua_getfield(L, 1, "update");
        lua_pushnumber(L, seconds < 0.25f ? seconds : 0.25f);
        platform_call(L, 1, 0);

        // A pet sits still most of the time, so a new picture comes when something moves, or ten times a second.
        if (lively() || now / 100000 != drawn) {
            if (drawn < 0) memory("before the first picture");
            lua_getfield(L, 1, "draw");
            platform_call(L, 0, 0);
            if (drawn < 0) printf("[ready] %d ms after the start\n", (int)(esp_timer_get_time() / 1000));
            drawn = now / 100000;
        }
        vTaskDelay(1); // 10 ms at most, and the chip rests
    }
}
#endif

void app_main(void)
{
    const board_t *board = board_named(BOARD);
    printf("BOARD %s, %dx%d\n", board->name, board->w, board->h);
    memory("at the start");
    disk_open();
    screen_open(board);
    draw_open(board->w, board->h);
    sound_open();
#ifdef TESTS
    tests_run(board);
#else
    touch_open(board);
    speaker_open(board);
    sound_start();
    memory("with the board's parts");
    start(board);
    memory("with the game");
    play();
#endif
}
