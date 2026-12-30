#include "art.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "drawings.h" // made by CMakeLists.txt

// Two numbers are no colours: they make what lies beneath one tone darker or lighter.
enum { EMPTY, SHADE, LIT };

_Static_assert(sizeof(drawing_t) == 36 && sizeof(age_t) == 48 && sizeof(moment_t) == 28 && sizeof(placed_t) == 24, "not the packed form");

typedef struct {
    int16_t x, y;
    uint16_t w, h;
    uint32_t rows_at;
} frame_t;
typedef struct {
    uint16_t ticks, frame;
} breath_t;
typedef struct {
    char name[16];
    uint32_t at;
} coat_t;
typedef struct {
    char mark[4];
    uint16_t count;
    uint8_t ticks, families;
    colour_t list[];
} colours_t;

static const void *find(const char *path, const char *mark)
{
    for (int i = 0; i < sizeof(drawings) / sizeof(drawings[0]); i++) {
        if (strcmp(drawings[i].path, path)) continue;
        if (memcmp(drawings[i].data, mark, 4)) break; // another form than this reader knows
        return drawings[i].data;
    }
    printf("ART STOPPED: no %s in the form %s\n", path, mark);
    abort();
}

static const colours_t *colours(void)
{
    static const colours_t *known;
    if (!known) known = find("colours", "FZC1");
    return known;
}

int art_ticks(void) { return colours()->ticks; }

int art_colours(const colour_t **list)
{
    *list = colours()->list;
    return colours()->count;
}

static const void *at(const drawing_t *d, uint32_t place) { return (const uint8_t *)d + place; }

const drawing_t *art_drawing(const char *folder, const char *name)
{
    char path[40];
    snprintf(path, sizeof(path), "%s/%s", folder, name);
    return find(path, "FZA1");
}

const age_t *art_age(const drawing_t *d, const char *name)
{
    const age_t *ages = at(d, d->ages_at);
    for (int i = 0; i < d->ages; i++) {
        if (!strcmp(ages[i].name, name)) return &ages[i];
    }
    return ages;
}

int art_coat(const drawing_t *d, const char *name)
{
    const coat_t *coats = at(d, d->coats_at);
    for (int i = 0; i < d->coats; i++) {
        if (!strcmp(coats[i].name, name)) return i;
    }
    return 0;
}

const placed_t *art_things(const drawing_t *room) { return at(room, room->things_at); }

const moment_t *art_moment(const drawing_t *d, const age_t *a, int number)
{
    return (const moment_t *)at(d, a->moments_at) + number;
}

int art_frame(const drawing_t *d, const age_t *a, int tick, const moment_t *moment, int moment_tick)
{
    const breath_t *breaths = at(d, a->breath_at);
    int breath = 0;
    for (int left = tick % a->length; left >= breaths[breath].ticks; breath++) left -= breaths[breath].ticks;
    if (!moment || moment_tick >= moment->length) return breaths[breath].frame;

    // Each step holds its ticks, then one frame for every step of the breath.
    const uint16_t *step = at(d, moment->steps_at);
    for (int left = moment_tick; left >= step[0]; step += 1 + a->breaths) left -= step[0];
    return step[1 + breath];
}

void art_paint(canvas_t *to, const drawing_t *d, const age_t *a, int frame, int coat, int x, int y, bool flip)
{
    const frame_t *f = (const frame_t *)at(d, a->frames_at) + frame;
    const uint8_t *worn = at(d, ((const coat_t *)at(d, d->coats_at))[coat].at);
    const uint16_t *rows = at(d, f->rows_at);
    const uint8_t *data = at(d, a->data_at);
    const colour_t *tones = colours()->list;
    int left = x + (flip ? -f->x - f->w : f->x), top = y + f->y;

    for (int r = 0; r < f->h; r++) {
        if (top + r < 0 || top + r >= to->h) continue;
        uint8_t *row = to->px + (top + r) * to->w;
        // Runs of equal pixels: the lower bits are the pixel, the upper ones how many more follow.
        const uint8_t *run = data + rows[r];
        for (int done = 0; done < f->w; run++) {
            int many = (*run >> d->bits) + 1;
            uint8_t c = worn[*run & ((1 << d->bits) - 1)];
            for (int i = done; c != EMPTY && i < done + many; i++) {
                int px = left + (flip ? f->w - 1 - i : i);
                if (px < 0 || px >= to->w) continue;
                row[px] = c == SHADE ? tones[row[px]].darker : c == LIT ? tones[row[px]].lighter : c;
            }
            done += many;
        }
    }
}
