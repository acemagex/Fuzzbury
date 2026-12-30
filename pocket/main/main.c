// The player for pocket boards: one pet in one room, with the rules of core/.
// It paints at half of the screen's size, and every pixel becomes 2x2 on the way to the screen.
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "art.h"
#include "board.h"
#include "esp_heap_caps.h"
#include "esp_random.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "rules.h"
#include "screen.h"

#define STRIP 16 // so many of our rows go to the screen at once
#define DAY (24 * 60 * 60)

typedef struct {
    const drawing_t *drawing;
    const age_t *age;
    int coat, x, y;
    bool flip;
} actor_t;

static const board_t *board;
static canvas_t canvas;
static uint16_t *strip;       // the finished rows, at the screen's size
static uint16_t colours[256]; // the palette as the screen wants it: RGB565, high byte first

static const drawing_t *room;
static int view_x, view_y; // the part of the room that the screen shows
static actor_t *things, pet;

static void memory(const char *when)
{
    printf("MEMORY %s: %u inside, %u outside free\n", when,
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT),
           (unsigned)heap_caps_get_free_size(MALLOC_CAP_SPIRAM));
}

static int within(int number, int low, int high) { return number < low ? low : number > high ? high : number; }

static void open_picture(void)
{
    canvas = (canvas_t){ board->w / 2, board->h / 2, NULL };
    canvas.px = heap_caps_calloc(canvas.w, canvas.h, MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT);
    strip = heap_caps_malloc(board->w * STRIP * 2 * sizeof(*strip), MALLOC_CAP_INTERNAL | MALLOC_CAP_DMA);
    assert(canvas.px && strip);
    const colour_t *list;
    int count = art_colours(&list);
    for (int i = 0; i < count; i++) {
        colours[i] = __builtin_bswap16((list[i].r >> 3) << 11 | (list[i].g >> 2) << 5 | list[i].b >> 3);
    }
}

// Every screen keeps the middle square of the room, and shows as much around it as fits.
static void open_room(const char *name)
{
    room = art_drawing("rooms", name);
    const age_t *size = art_age(room, "one");
    view_x = within(room->middle_x + (room->middle_w - canvas.w) / 2, 0, size->w - canvas.w);
    view_y = within(room->middle_y + (room->middle_h - canvas.h) / 2, 0, size->h - canvas.h);
    things = calloc(room->things, sizeof(*things));
    assert(things);
    for (int i = 0; i < room->things; i++) {
        const placed_t *p = art_things(room) + i;
        const drawing_t *d = art_drawing("things", p->name);
        things[i] = (actor_t){ d, art_age(d, "one"), p->coat, p->x, p->y, p->flip };
    }
}

static void open_pet(void)
{
    look_t look = rules_look();
    printf("LOOK %s, %s, %s, %s\n", look.species, look.coat, look.age, look.mood);
    const drawing_t *d = art_drawing("species", look.species);
    pet = (actor_t){ d, art_age(d, look.age), art_coat(d, look.coat),
                     room->middle_x + room->middle_w / 2, room->middle_y + room->middle_h * 9 / 10, false };
}

static void paint_actor(const actor_t *a, int frame)
{
    int x = a->x - view_x, y = a->y - view_y;
    if (a->age->shadow != NO_SHADOW) art_paint(&canvas, a->drawing, a->age, a->age->shadow, a->coat, x, y, a->flip);
    art_paint(&canvas, a->drawing, a->age, frame, a->coat, x, y, a->flip);
}

static void paint(int pet_frame)
{
    art_paint(&canvas, room, art_age(room, "one"), 0, 0, -view_x, -view_y, false);
    bool painted = false;
    for (int i = 0; i < room->things; i++) {
        // The pet stands before what is further back, and behind the rest.
        if (!painted && things[i].drawing->place == STANDS && things[i].y > pet.y) {
            paint_actor(&pet, pet_frame);
            painted = true;
        }
        paint_actor(&things[i], art_frame(things[i].drawing, things[i].age, 0, NULL, 0));
    }
    if (!painted) paint_actor(&pet, pet_frame);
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

// One of the pet's small movements; those with a higher weight come more often.
static const moment_t *any_moment(void)
{
    int all = 0;
    for (int i = 0; i < pet.age->moments; i++) all += art_moment(pet.drawing, pet.age, i)->weight;
    if (!all) return NULL;
    int at = esp_random() % all, i = 0;
    while (at >= art_moment(pet.drawing, pet.age, i)->weight) at -= art_moment(pet.drawing, pet.age, i++)->weight;
    return art_moment(pet.drawing, pet.age, i);
}

static void live(int32_t now)
{
    int second = art_ticks(), pictures = 0, moment_tick = 0;
    const moment_t *moment = NULL;
    int64_t painting = 0, sending = 0;
    TickType_t woke = xTaskGetTickCount();
    for (int tick = 0;; tick++) {
        if (tick % second == 0 && rules_step(now + tick / second)) {
            moment = any_moment();
            moment_tick = 0;
        }
        int64_t start = esp_timer_get_time();
        paint(art_frame(pet.drawing, pet.age, tick, moment, moment_tick++));
        int64_t painted = esp_timer_get_time();
        show();
        painting += painted - start;
        sending += esp_timer_get_time() - painted;
        if (++pictures == 100) {
            memory("while it lives");
            printf("STACK %u bytes never used\n", (unsigned)uxTaskGetStackHighWaterMark(NULL));
            printf("LIFE goes on. A picture took %d us to paint and %d us to send\n", (int)(painting / 100), (int)(sending / 100));
            painting = sending = pictures = 0;
        }
        vTaskDelayUntil(&woke, pdMS_TO_TICKS(1000 / second));
    }
}

void app_main(void)
{
    board = board_named(BOARD);
    printf("BOARD %s, %dx%d\n", board->name, board->w, board->h);
    memory("at the start");
    rules_test();

    rules_open();
    memory("with Lua and the rules");
    int32_t now = 364 * DAY; // there is no clock yet
    rules_start(now);
    memory("with one pet");
    rules_day(now);
    printf("LUA holds %d KB\n", rules_kilobytes());

    open_picture();
    open_room("mint");
    open_pet();
    memory("with the picture");
    screen_open(board);
    memory("with the screen");
    live(now + DAY);
}
