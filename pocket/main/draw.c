#include "draw.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "esp_heap_caps.h"
#include "files.h"
#include "parts.h"

#define STRIP 32          // so many of the screen's rows go there at once
#define INSIDE_MOST 65536 // a larger picture would take too much of the fast memory; only a test has one
#define INSIDE (MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT)

// ---- The packed drawings: art/README.md ----

typedef struct {
    char mark[4];
    uint8_t bits, values, coats, ages;
    uint32_t coats_at, ages_at, things_at;
} drawing_t; // what follows is about rooms and things, which the game reads for itself
typedef struct {
    char name[16];
    uint16_t w, h, frames, shadow, length, breaths, moments, unused;
    uint32_t frames_at, breath_at, moments_at, rows_at;
} age_t;
typedef struct {
    char name[16];
    uint32_t colours_at;
} coat_t;
typedef struct {
    int16_t x, y;
    uint16_t w, h;
    uint32_t list_at;
} frame_t;
typedef struct {
    uint8_t r, g, b, solid, darker, lighter;
} colour_t;
typedef struct {
    char mark[4];
    uint16_t count;
    uint8_t ticks, families;
    colour_t list[];
} colours_t;
typedef struct {
    char mark[4];
    uint8_t height, base, gap, unused;
    uint16_t count, unused2;
    struct {
        uint32_t code;
        uint16_t w, unused;
        uint32_t at;
    } list[];
} letters_t;
_Static_assert(sizeof(age_t) == 48 && sizeof(coat_t) == 20 && sizeof(frame_t) == 12 && sizeof(colour_t) == 6, "not the packed form");

static const colours_t *palette;
static const letters_t *letters;

// ---- The picture ----

static struct {
    int w, h, left, top, scale; // the screen, and where the corner of the art pixel 0,0 is on it
    int x, y, wide, high;       // the art pixels that the picture holds: all that the screen shows a part of
    int x1, y1, x2, y2;         // where may be painted now, counted from the picture's own corner
    uint8_t *px;
    size_t size;
} now;

// Shade and light let shine through what lies beneath, as on every other platform. Each mixture that a picture needs gets
// one of the places that the palette leaves free, until the next picture.
enum { EMPTY, SHADE, LIT };
static struct {
    uint8_t r, g, b;
} tones[256];
static uint8_t mixtures[256][2];
static int count;

static uint16_t *line, *strip;

void draw_open(int w, int h)
{
    palette = files_find("art/colours.bin", NULL);
    letters = files_find("art/letters.bin", NULL);
    assert(palette && !memcmp(palette->mark, "FZC1", 4) && letters && !memcmp(letters->mark, "FZL1", 4));
    now.w = w, now.h = h;
    for (int i = 0; i < palette->count; i++) {
        tones[i].r = palette->list[i].r, tones[i].g = palette->list[i].g, tones[i].b = palette->list[i].b;
    }
    heap_caps_free(line);
    heap_caps_free(strip);
    line = heap_caps_malloc((w + 16) * sizeof(*line), INSIDE);
    strip = heap_caps_malloc(w * STRIP * sizeof(*strip), INSIDE | MALLOC_CAP_DMA);
    assert(line && strip);
}

bool draw_colour(const char *name, uint8_t *colour)
{
    size_t length = strcspn(name, "*-+");
    int tone = name[length] == '*' ? 0 : name[length] == '-' ? 1 : name[length] == '+' ? 3 : 2;
    if (name[length] && name[length + 1]) return false;
    const char(*families)[16] = (const char(*)[16])(palette->list + palette->count);
    for (int i = 0; i < palette->families; i++) {
        if (strncmp(families[i], name, length) || families[i][length]) continue;
        *colour = 3 + i * 4 + tone;
        return true;
    }
    return false;
}

// Rounds down, also below zero.
static int divided(int number, int by) { return (number < 0 ? number - by + 1 : number) / by; }

void draw_begin(uint8_t colour, int left, int top, int scale)
{
    assert(scale >= 1 && scale <= 16);
    now.left = left, now.top = top, now.scale = scale;
    now.x = divided(-left, scale), now.y = divided(-top, scale);
    now.wide = divided(now.w - 1 - left, scale) - now.x + 1;
    now.high = divided(now.h - 1 - top, scale) - now.y + 1;
    size_t size = now.wide * now.high;
    if (size > now.size) {
        heap_caps_free(now.px);
        now.px = size > INSIDE_MOST ? NULL : heap_caps_malloc(size, INSIDE);
        if (!now.px) now.px = heap_caps_malloc(size, MALLOC_CAP_SPIRAM);
        assert(now.px);
        now.size = size;
    }
    memset(now.px, colour, size);
    memset(mixtures, 0, sizeof(mixtures));
    count = palette->count;
    draw_no_window();
}

void draw_no_window(void) { now.x1 = now.y1 = 0, now.x2 = now.wide, now.y2 = now.high; }

static int most(int a, int b) { return a > b ? a : b; }
static int least(int a, int b) { return a < b ? a : b; }

void draw_window(int x, int y, int w, int h)
{
    now.x1 = most(0, x - now.x), now.y1 = most(0, y - now.y);
    now.x2 = least(now.wide, x - now.x + w), now.y2 = least(now.high, y - now.y + h);
}

void draw_fill(uint8_t colour, int x, int y, int w, int h)
{
    int x1 = most(now.x1, x - now.x), x2 = least(now.x2, x - now.x + w);
    int y1 = most(now.y1, y - now.y), y2 = least(now.y2, y - now.y + h);
    for (int row = y1; x1 < x2 && row < y2; row++) memset(now.px + row * now.wide + x1, colour, x2 - x1);
}

static uint8_t mix(uint8_t beneath, int with)
{
    if (mixtures[beneath][with - SHADE]) return mixtures[beneath][with - SHADE];
    if (count == 256) return beneath; // so many never lie on one another
    const colour_t *c = &palette->list[with];
    int through = 255 - c->solid;
    tones[count].r = (c->r * c->solid + tones[beneath].r * through + 127) / 255;
    tones[count].g = (c->g * c->solid + tones[beneath].g * through + 127) / 255;
    tones[count].b = (c->b * c->solid + tones[beneath].b * through + 127) / 255;
    return mixtures[beneath][with - SHADE] = count++;
}

const char *draw_frame(const char *path, const char *name, int number, int coat, int x, int y)
{
    char file[48];
    snprintf(file, sizeof(file), "art/%s.bin", path);
    const uint8_t *all = files_find(file, NULL);
    const drawing_t *d = (const drawing_t *)all;
    if (!d || memcmp(d->mark, "FZA1", 4)) return "drawing";
    const age_t *a = (const age_t *)(all + d->ages_at), *end = a + d->ages;
    while (a < end && strcmp(a->name, name)) a++;
    if (a == end) return "age";
    if (number < 1 || number > a->frames) return "frame";
    if (coat < 1 || coat > d->coats) return "coat";

    const frame_t *f = (const frame_t *)(all + a->frames_at) + number - 1;
    const uint8_t *worn = all + ((const coat_t *)(all + d->coats_at))[coat - 1].colours_at;
    const uint16_t *rows = (const uint16_t *)(all + f->list_at);
    int left = x + f->x - now.x, top = y + f->y - now.y;
    int first = most(0, now.y1 - top), last = least(f->h, now.y2 - top);
    for (int r = first; r < last; r++) {
        uint8_t *row = now.px + (top + r) * now.wide;
        // Runs of equal pixels: the lower bits are the pixel, the upper ones how many more follow.
        const uint8_t *run = all + a->rows_at + rows[r];
        for (int at = left, over = left + f->w; at < over; run++) {
            int next = at + (*run >> d->bits) + 1;
            uint8_t c = worn[*run & ((1 << d->bits) - 1)];
            int from = most(at, now.x1), to = least(next, now.x2);
            at = next;
            if (c == EMPTY || from >= to) continue;
            if (c == SHADE || c == LIT) {
                for (int i = from; i < to; i++) row[i] = mix(row[i], c);
            } else {
                memset(row + from, c, to - from);
            }
        }
    }
    return NULL;
}

// The next letter's Unicode number. The game hands in only whole letters, those of the pack.
static uint32_t next_letter(const char **text)
{
    const uint8_t *t = (const uint8_t *)*text;
    uint32_t code = *t++;
    int more = code < 0x80 ? 0 : code < 0xE0 ? 1 : code < 0xF0 ? 2 : 3;
    if (more) code &= 0x3F >> more;
    for (; more && (*t & 0xC0) == 0x80; more--) code = code << 6 | (*t++ & 0x3F);
    *text = (const char *)t;
    return code;
}

const char *draw_text(uint8_t colour, const char *text, int x, int y)
{
    int left = x - now.x, top = y - now.y;
    int first = most(0, now.y1 - top), last = least(letters->height, now.y2 - top);
    while (*text) {
        uint32_t code = next_letter(&text);
        int i = 0;
        while (i < letters->count && letters->list[i].code != code) i++;
        if (i == letters->count) return "letter";
        int w = letters->list[i].w, bytes = (w + 7) / 8;
        const uint8_t *rows = (const uint8_t *)letters + letters->list[i].at;
        for (int r = first; r < last; r++) {
            uint8_t *row = now.px + (top + r) * now.wide;
            for (int c = 0; c < w; c++) {
                int at = left + c;
                if (at >= now.x1 && at < now.x2 && rows[r * bytes + c / 8] & 0x80 >> c % 8) row[at] = colour;
            }
        }
        left += w + letters->gap;
    }
    return NULL;
}

// ---- To the screen ----

void draw_finish(void)
{
    // As the screen wants them: 5, 6 and 5 bits, the nearest that there are, and the high byte first.
    static uint16_t colours[256];
    for (int i = 0; i < count; i++) {
        int r = (tones[i].r * 31 + 127) / 255, g = (tones[i].g * 63 + 127) / 255, b = (tones[i].b * 31 + 127) / 255;
        colours[i] = __builtin_bswap16(r << 11 | g << 5 | b);
    }
    int scale = now.scale, skip = -now.left - now.x * scale; // so much of the first column lies left of the screen
    int filled = 0, last = -1;
    for (int y = 0; y < now.h; y++) {
        int row = divided(y - now.top, scale) - now.y;
        if (row != last) {
            const uint8_t *from = now.px + row * now.wide;
            uint16_t *to = line, *end = line + now.w;
            for (int i = skip; i < scale && to < end; i++) *to++ = colours[from[0]];
            int x = 1;
            if (scale == 2) {
                for (; to + 1 < end; x++, to += 2) to[0] = to[1] = colours[from[x]];
            }
            for (; to < end; x++) {
                for (int i = 0; i < scale && to < end; i++) *to++ = colours[from[x]];
            }
            last = row;
        }
        memcpy(strip + filled * now.w, line, now.w * sizeof(*line));
        if (++filled == STRIP || y == now.h - 1) {
            screen_send(y + 1 - filled, filled, strip);
            filled = 0;
        }
    }
}
