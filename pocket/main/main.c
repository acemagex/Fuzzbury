// The player for pocket boards: one pet in one room, with the rules of core/.
// It paints at half of the screen's size, and every pixel becomes 2x2 on the way to the screen.
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "board.h"
#include "draw.h"
#include "esp_heap_caps.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "rules.h"
#include "screen.h"

#define STRIP 16 // so many of our rows go to the screen at once

static const board_t *board;
static canvas_t canvas;
static uint16_t *strip;       // the finished rows, at the screen's size
static uint16_t colours[256]; // the palette as the screen wants it: RGB565, high byte first

static void memory(const char *when)
{
    printf("MEMORY %s: %u inside, %u outside free\n", when,
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT),
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_SPIRAM));
}

static uint16_t colour(uint8_t r, uint8_t g, uint8_t b)
{
    return __builtin_bswap16((r >> 3) << 11 | (g >> 2) << 5 | b >> 3);
}

static void show(void)
{
    int w = board->w;
    for (int y = 0; y < canvas.h; y += STRIP) {
        int rows = canvas.h - y < STRIP ? canvas.h - y : STRIP;
        for (int r = 0; r < rows; r++) {
            const uint8_t *from = canvas.px + (y + r) * canvas.w;
            uint16_t *to = strip + r * 2 * w;
            for (int x = 0; x < canvas.w; x++) to[x * 2] = to[x * 2 + 1] = colours[from[x]];
            memcpy(to + w, to, w * sizeof(*to));
        }
        screen_send(y * 2, rows * 2, strip);
    }
}

void app_main(void)
{
    board = board_named(BOARD);
    printf("BOARD %s, %dx%d\n", board->name, board->w, board->h);
    memory("at the start");
    rules_test();
    memory("after the tests");

    rules_open();
    memory("with Lua and the rules");
    int32_t now = 364 * 24 * 60 * 60; // no clock yet
    rules_start(now);
    memory("with one pet");
    rules_day(now);
    now += 24 * 60 * 60;
    printf("LUA holds %d KB\n", rules_kilobytes());

    canvas = (canvas_t){ board->w / 2, board->h / 2, NULL };
    canvas.px = heap_caps_calloc(canvas.w, canvas.h, MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT);
    strip = heap_caps_malloc(board->w * STRIP * 2 * sizeof(*strip), MALLOC_CAP_INTERNAL | MALLOC_CAP_DMA);
    assert(canvas.px && strip);
    screen_open(board);
    memory("with the picture");

    colours[1] = colour(0xae, 0xe0, 0xc6);
    colours[2] = colour(0xf7, 0xe3, 0xc2);
    colours[3] = colour(0xec, 0xb4, 0x73);
    draw_box(&canvas, 0, 0, canvas.w, canvas.h, 1);
    draw_box(&canvas, 0, canvas.h * 2 / 3, canvas.w, canvas.h, 2);
    draw_box(&canvas, canvas.w / 2 - 80, canvas.h / 2 - 80, 160, 160, 3);
    int64_t started = esp_timer_get_time();
    show();
    printf("PAINTED in %d us\n", (int)(esp_timer_get_time() - started));
    printf("STACK %u bytes never used\n", (unsigned)uxTaskGetStackHighWaterMark(NULL));
    printf("END\n");
}
