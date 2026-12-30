// The packed drawings (build/pack/pocket/; their form: art/README.md), read where they lie in the storage,
// and painting with them. We paint at half of the screen's size: one byte for each pixel, a number in the palette.
#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
    int w, h;
    uint8_t *px;
} canvas_t;

typedef struct {
    char mark[4];
    uint8_t bits, values, coats, ages;
    uint32_t coats_at, ages_at, things_at;
    uint16_t things;
    uint8_t place, unused;
    uint16_t floor, middle_x, middle_y, middle_w, middle_h, unused2;
} drawing_t;

typedef struct {
    char name[16];
    uint16_t w, h, frames, shadow, length, breaths, moments, unused;
    uint32_t frames_at, breath_at, moments_at, data_at;
} age_t;

typedef struct {
    char name[16];
    uint16_t weight, length, steps, unused;
    uint32_t steps_at;
} moment_t;

// A thing in a room.
typedef struct {
    char name[16];
    int16_t x, y;
    uint8_t coat, flip;
    uint16_t unused;
} placed_t;

enum { STANDS, HANGS, LIES }; // `place`: on the floor, on the wall, flat under everything
#define NO_SHADOW 65535

typedef struct {
    uint8_t r, g, b, solid, darker, lighter;
} colour_t;

int art_ticks(void); // how many steps of a movement there are in a second
int art_colours(const colour_t **list);

const drawing_t *art_drawing(const char *folder, const char *name); // stops when there is none
const age_t *art_age(const drawing_t *d, const char *name);         // the first, when there is none
int art_coat(const drawing_t *d, const char *name);                 // the same
const placed_t *art_things(const drawing_t *room);
const moment_t *art_moment(const drawing_t *d, const age_t *a, int number);

// The frame that shows at a tick. `moment` may be NULL; then only the breath goes on.
int art_frame(const drawing_t *d, const age_t *a, int tick, const moment_t *moment, int moment_tick);

// x, y: where the drawing stands, the middle of its lower edge; for a room its upper left corner.
void art_paint(canvas_t *to, const drawing_t *d, const age_t *a, int frame, int coat, int x, int y, bool flip);
