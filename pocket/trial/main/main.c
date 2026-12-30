// The trial for issue 68: runs play.lua, and with it today's game/, on the emulated board, and counts.
// It is no player: nothing here goes onto a real screen.
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../../main/art.h"
#include "esp_cpu.h"
#include "esp_heap_caps.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "lauxlib.h"
#include "lua.h"
#include "lualib.h"

#define INSIDE (MALLOC_CAP_INTERNAL | MALLOC_CAP_8BIT)
#define OUTSIDE (MALLOC_CAP_SPIRAM | MALLOC_CAP_8BIT)

extern const char files[], code[], lines[]; // gather.js: a list, a zero, what is in the files
extern const uint8_t drawing_letters[];

// ---- The files ----

typedef enum { TEXT, IN_PLACE, IN_PLACE_WITH_LINES, FORMS } form_t;
static const char *form_names[] = { "compiled on the board", "compiled before, read in the storage", "the same, with line numbers for errors" };
static form_t form;
static bool repaired;

typedef struct {
    char path[48];
    struct {
        const char *at;
        int size;
    } as[FORMS];
} file_t;
static file_t list[96];
static int count;

// All three hold the same files in the same order.
static void read_list(const char *from, form_t as)
{
    const char *contents = from + (strlen(from) + 4) / 4 * 4;
    int number = 0, at, size;
    for (const char *line = from; *line; line = strchr(line, '\n') + 1) {
        assert(number < 96);
        file_t *f = &list[number++];
        int found = sscanf(line, "%47s %d %d", f->path, &at, &size);
        assert(found == 3);
        f->as[as].at = contents + at;
        f->as[as].size = size;
    }
    count = number;
}

static file_t *find(const char *path)
{
    for (int i = 0; i < count; i++) {
        if (!strcmp(list[i].path, path)) return &list[i];
    }
    return NULL;
}

// ---- Lua's memory. Each block costs four bytes more than it holds. ----

static uint32_t where;
static size_t held, most;
static uint64_t made; // all bytes that were ever asked for

static void *hand_out(void *counted, void *old, size_t old_size, size_t size)
{
#ifdef ONLY_WORK // counting the memory would count as work
    if (!size) {
        heap_caps_free(old);
        return NULL;
    }
    if (!old || size > old_size) made += old ? size - old_size : size;
    return heap_caps_realloc(old, size, where);
#endif
    size_t before = old ? heap_caps_get_allocated_size(old) + 4 : 0;
    if (!size) {
        heap_caps_free(old);
        if (counted) held -= before;
        return NULL;
    }
    void *block = heap_caps_realloc(old, size, counted ? where : OUTSIDE);
    if (!block || !counted) return block;
    held += heap_caps_get_allocated_size(block) + 4 - before;
    if (held > most) most = held;
    if (!old) old_size = 0;
    if (size > old_size) made += size - old_size;
    return block;
}

static int on_load(lua_State *L)
{
    char path[56];
    snprintf(path, sizeof(path), "plain/%s", luaL_checkstring(L, 1));
    file_t *f = repaired ? NULL : find(path);
    if (!f) f = find(path + 6);
    if (!f) return 0;
    path[0] = '@';
    strcpy(path + 1, f->path);
    int result = luaL_loadbufferx(L, f->as[form].at, f->as[form].size, path, form == TEXT ? "t" : "B"); // "B": and it stays there
    if (result != LUA_OK) return lua_error(L);
    return 1;
}

static int on_list(lua_State *L)
{
    const char *folder = luaL_checkstring(L, 1);
    size_t length = strlen(folder);
    lua_newtable(L);
    for (int i = 0, n = 0; i < count; i++) {
        const char *path = list[i].path;
        if (strncmp(path, folder, length) || path[length] != '/' || strchr(path + length + 1, '/')) continue;
        lua_pushstring(L, path + length + 1);
        lua_rawseti(L, -2, ++n);
    }
    return 1;
}

// ---- The platform: what paint.lua asks for ----

typedef struct {
    uint32_t cycles, steps, bytes, frames, fills, texts, letters, widths, pictures, clips, pixels;
} work_t;
static work_t work;
static bool painting;
static canvas_t canvas, seen; // all of it, and what may be painted on: only rows can be cut off

typedef struct {
    const drawing_t *drawing;
    const age_t *age;
} from_t;
typedef struct { // as in art.c
    int16_t x, y;
    uint16_t w, h;
    uint32_t rows_at;
} frame_t;

static int p_open(lua_State *L)
{
    static from_t known[64];
    const drawing_t *d = art_drawing(luaL_checkstring(L, 1), luaL_checkstring(L, 2));
    const age_t *a = art_age(d, luaL_checkstring(L, 3));
    for (int i = 0; i < 64; i++) {
        if (!known[i].age) known[i] = (from_t){ d, a };
        if (known[i].age != a) continue;
        lua_pushlightuserdata(L, &known[i]);
        return 1;
    }
    return luaL_error(L, "too many drawings");
}

static int p_frame(lua_State *L)
{
    const from_t *from = lua_touserdata(L, 1);
    int coat = luaL_checkinteger(L, 2) - 1, number = luaL_checkinteger(L, 3) - 1;
    int x = luaL_checkinteger(L, 4), y = luaL_checkinteger(L, 5);
    const frame_t *f = (const frame_t *)((const uint8_t *)from->drawing + from->age->frames_at) + number;
    work.frames++;
    work.pixels += f->w * f->h;
    if (painting) art_paint(&seen, from->drawing, from->age, number, coat, x, y - (canvas.h ? (seen.px - canvas.px) / canvas.w : 0), false);
    return 0;
}

static int p_fill(lua_State *L)
{
    int colour = luaL_checkinteger(L, 1), x = luaL_checkinteger(L, 2), y = luaL_checkinteger(L, 3);
    int w = luaL_checkinteger(L, 4), h = luaL_checkinteger(L, 5);
    work.fills++;
    work.pixels += w * h;
    if (!painting) return 0;
    if (x < 0) w += x, x = 0;
    if (y < 0) h += y, y = 0;
    if (x + w > canvas.w) w = canvas.w - x;
    if (y + h > canvas.h) h = canvas.h - y;
    for (int r = 0; w > 0 && r < h; r++) memset(canvas.px + (y + r) * canvas.w + x, colour, w);
    return 0;
}

static void dot(int colour, int x, int y)
{
    if (x >= 0 && y >= 0 && x < canvas.w && y < canvas.h) canvas.px[y * canvas.w + x] = colour;
}

static int p_picture(lua_State *L)
{
    size_t size;
    const char *pixels = luaL_checklstring(L, 1, &size);
    int w = luaL_checkinteger(L, 2), h = luaL_checkinteger(L, 3), x = luaL_checkinteger(L, 4), y = luaL_checkinteger(L, 5);
    luaL_argcheck(L, size == w * h, 1, "not the right size");
    work.pictures++;
    work.pixels += w * h;
    for (int i = 0; painting && i < w * h; i++) {
        if (pixels[i]) dot(pixels[i], x + i % w, y + i / w);
    }
    return 0;
}

typedef struct {
    uint32_t code;
    uint16_t w, zero;
    uint32_t at;
} letter_t;

static const letter_t *letter(int code)
{
    static const letter_t *known[256];
    if (known[code]) return known[code];
    const letter_t *all = (const letter_t *)(drawing_letters + 12);
    int letters = *(const uint16_t *)(drawing_letters + 8);
    for (int i = 0; i < letters; i++) {
        if (all[i].code == code) return known[code] = &all[i];
    }
    return NULL;
}

static int p_width(lua_State *L)
{
    int w = 0;
    work.widths++;
    for (const char *c = luaL_checkstring(L, 1); *c; c++) {
        const letter_t *l = letter((uint8_t)*c);
        w += (l ? l->w : 0) + drawing_letters[6];
    }
    lua_pushinteger(L, w);
    return 1;
}

static int p_text(lua_State *L)
{
    const char *text = luaL_checkstring(L, 1);
    int x = luaL_checkinteger(L, 2), y = luaL_checkinteger(L, 3), colour = luaL_checkinteger(L, 4), high = drawing_letters[4];
    work.texts++;
    for (; *text; text++) {
        const letter_t *l = letter((uint8_t)*text);
        if (!l) continue;
        work.letters++;
        work.pixels += l->w * high;
        const uint8_t *rows = drawing_letters + l->at;
        int bytes = (l->w + 7) / 8;
        for (int r = 0; painting && r < high; r++) {
            for (int c = 0; c < l->w; c++) {
                if (rows[r * bytes + c / 8] & (0x80 >> c % 8)) dot(colour, x + c, y + r);
            }
        }
        x += l->w + drawing_letters[6];
    }
    return 0;
}

static int p_clip(lua_State *L)
{
    work.clips++;
    seen = canvas;
    if (lua_gettop(L) == 0) return 0;
    int y = luaL_checkinteger(L, 2), h = luaL_checkinteger(L, 4);
    seen.px += y * canvas.w;
    seen.h = h;
    return 0;
}

static int p_start(lua_State *L)
{
    int w = luaL_checkinteger(L, 1), h = luaL_checkinteger(L, 2);
    if (painting && (w != canvas.w || h != canvas.h)) {
        heap_caps_free(canvas.px);
        canvas = (canvas_t){ w, h, heap_caps_calloc(w, h, INSIDE) };
        assert(canvas.px);
    }
    seen = canvas;
    return 0;
}

static int p_finish(lua_State *L) { return 0; }

// ---- Counting ----

volatile uint32_t trial_mark; // for work.c: 1 update, 2 draw, 0 over, 3 write the sums down
static uint32_t steps;
typedef struct {
    const char *name;
    int times;
    uint32_t most; // cycles
    uint64_t cycles, steps, bytes, frames, fills, texts, letters, widths, pictures, clips, pixels;
} slot_t;
static slot_t slots[2];

static void count_step(lua_State *L, lua_Debug *about) { steps++; }

static int on_slot(lua_State *L)
{
    const char *name = luaL_checkstring(L, 1);
    slot_t *s = &slots[!strcmp(name, "draw")];
    s->name = s == slots ? "update" : "draw";
    work = (work_t){ 0 };
    uint32_t steps_before = steps;
    uint64_t made_before = made;
    lua_settop(L, 2);
    trial_mark = 1 + (s - slots);
    uint32_t start = esp_cpu_get_cycle_count();
    lua_call(L, 0, 0);
    uint32_t took = esp_cpu_get_cycle_count() - start;
    trial_mark = 0;
    s->times++;
    if (took > s->most) s->most = took;
    s->cycles += took;
    s->steps += steps - steps_before;
    s->bytes += made - made_before;
#define ADD(what) s->what += work.what
    ADD(frames); ADD(fills); ADD(texts); ADD(letters); ADD(widths); ADD(pictures); ADD(clips); ADD(pixels);
    return 0;
}

static int on_report(lua_State *L)
{
    trial_mark = 3;
    for (slot_t *s = slots; s < slots + 2; s++) {
        if (!s->times) continue;
#define EACH(what) (unsigned)((s->what + s->times / 2) / s->times)
        printf("WORK %s | %s | %d times | %u steps | %u cycles, at most %u | %u new bytes | %u frames %u areas %u texts %u letters %u widths %u signs %u clips | %u pixels\n",
               luaL_checkstring(L, 1), s->name, s->times, EACH(steps), EACH(cycles), (unsigned)s->most, EACH(bytes),
               EACH(frames), EACH(fills), EACH(texts), EACH(letters), EACH(widths), EACH(pictures), EACH(clips), EACH(pixels));
        *s = (slot_t){ 0 };
    }
    return 0;
}

static int on_memory(lua_State *L)
{
    size_t before = held;
    lua_gc(L, LUA_GCCOLLECT);
    lua_gc(L, LUA_GCCOLLECT);
    printf("MEMORY %s | %s | %u KB, %u KB tidied up | at most %u KB so far\n", form_names[form], luaL_checkstring(L, 1),
           (unsigned)(before + 512) / 1024, (unsigned)(held + 512) / 1024, (unsigned)(most + 512) / 1024);
    return 0;
}

// The picture that lies in the memory, at double size, in the form of screen_log.c.
static int on_picture(lua_State *L)
{
    if (!canvas.px) return 0;
    const colour_t *colours;
    art_colours(&colours);
    printf("PICTURE %s %d %d %s\n", luaL_checkstring(L, 1), canvas.w * 2, canvas.h * 2, canvas.w == canvas.h ? "round" : "square");
    for (int y = 0; y < canvas.h; y++) {
        const uint8_t *row = canvas.px + y * canvas.w;
        for (int x = 0, run; x < canvas.w; x += run) {
            for (run = 1; x + run < canvas.w && row[x + run] == row[x]; run++) {}
            const colour_t *c = &colours[row[x]];
            printf("%s%x:%04x", x ? " " : "", run * 2, (c->r >> 3) << 11 | (c->g >> 2) << 5 | c->b >> 3);
        }
        puts("\n=");
    }
    puts("PICTURE END");
    return 0;
}

// ---- Each part of the trial has a Lua of its own ----

static int tell_where(lua_State *L)
{
    luaL_traceback(L, L, lua_tostring(L, 1), 1);
    return 1;
}

typedef struct {
    const char *what; // a function of play.lua
    int board;        // 1 or 2, or 0 when it takes none
    const char *name;
    bool outside, repaired, painting, steps;
    form_t form;
    int pause; // Lua tidies up when its memory has grown to so many percent; 250 is its own
} part_t;

static void run(part_t p)
{
    where = p.outside ? OUTSIDE : INSIDE;
    held = most = 0;
    form = p.form, repaired = p.repaired, painting = p.painting;
    printf("PART %s %d %s, %s, memory %s, %s\n", p.what, p.board, p.name ? p.name : "", form_names[form],
           p.outside ? "outside" : "inside", repaired ? "repaired" : "as it is");
    if (p.pause) printf("PAUSE %d %%\n", p.pause);
    uint32_t start = xTaskGetTickCount();
    lua_State *L = lua_newstate(hand_out, &held, 1);
    if (L) {
        luaL_openlibs(L);
        if (p.pause) lua_gc(L, LUA_GCPARAM, LUA_GCPPAUSE, p.pause);
        printf("MEMORY Lua with all of its own libraries: %u KB\n", (unsigned)(held + 512) / 1024);
        static const luaL_Reg on[] = { { "load", on_load }, { "list", on_list }, { "memory", on_memory }, { "slot", on_slot },
                                       { "report", on_report }, { "picture", on_picture }, { NULL, NULL } };
        static const luaL_Reg platform[] = { { "open", p_open }, { "frame", p_frame }, { "fill", p_fill }, { "picture", p_picture },
                                             { "width", p_width }, { "text", p_text }, { "clip", p_clip }, { "start", p_start },
                                             { "finish", p_finish }, { NULL, NULL } };
        lua_pushcfunction(L, tell_where);
        lua_pushcfunction(L, on_load);
        lua_pushstring(L, "pocket/trial/play.lua");
        int bad = lua_pcall(L, 1, 1, 1);
        if (!bad) {
            luaL_newlib(L, on);
            luaL_newlib(L, platform);
            lua_setfield(L, -2, "platform");
            bad = lua_pcall(L, 1, 1, 1);
        }
        if (!bad) {
            lua_getfield(L, -1, p.what);
            int arguments = 0;
            if (p.board) {
                lua_getfield(L, -2, "boards");
                lua_rawgeti(L, -1, p.board);
                lua_remove(L, -2);
                arguments++;
            }
            if (p.name) {
                lua_pushstring(L, p.name);
                arguments++;
            }
            if (p.steps) lua_sethook(L, count_step, LUA_MASKCOUNT, 1);
            bad = lua_pcall(L, arguments, 0, 1);
            lua_sethook(L, NULL, 0, 0);
        }
        if (bad) printf("BROKE %s %d: %s\n", p.what, p.board, lua_tostring(L, -1));
        memset(slots, 0, sizeof(slots));
        lua_close(L);
    } else {
        printf("BROKE %s: no memory for Lua itself\n", p.what);
    }
    printf("PART over: at most %u KB, stack %u bytes never used, %u ticks\n", (unsigned)(most + 512) / 1024,
           (unsigned)uxTaskGetStackHighWaterMark(NULL), (unsigned)(xTaskGetTickCount() - start));
}

// So many steps of the processor take how many of its cycles? Only an emulator that counts steps can tell.
static void calibrate(void)
{
    uint32_t start = esp_cpu_get_cycle_count();
    int left = 1000000;
    asm volatile("1: addi %0, %0, -1\n bnez %0, 1b" : "+r"(left));
    printf("CALIBRATION 2000000 steps of the processor: %u cycles\n", (unsigned)(esp_cpu_get_cycle_count() - start));
}

// What main.c of the player does with a finished picture: each pixel becomes 2x2, in 16 bits, 16 rows at a time.
static void enlarge(void)
{
    if (!canvas.px) return;
    static uint16_t colours[256];
    int w = canvas.w * 2;
    uint16_t *strip = heap_caps_malloc(w * 32 * sizeof(*strip), INSIDE);
    assert(strip);
    trial_mark = 2;
    uint32_t start = esp_cpu_get_cycle_count();
    for (int y = 0; y < canvas.h; y++) {
        const uint8_t *from = canvas.px + y * canvas.w;
        uint16_t *to = strip + y % 16 * 2 * w;
        for (int x = 0; x < canvas.w; x++) to[x * 2] = to[x * 2 + 1] = colours[from[x]];
        memcpy(to + w, to, w * sizeof(*to));
    }
    uint32_t took = esp_cpu_get_cycle_count() - start;
    trial_mark = 0;
    trial_mark = 3;
    printf("WORK enlarging %dx%d for the screen: %u cycles\n", canvas.w, canvas.h, (unsigned)took);
    heap_caps_free(strip);
}

void app_main(void)
{
    read_list(files, TEXT);
    read_list(code, IN_PLACE);
    read_list(lines, IN_PLACE_WITH_LINES);
    printf("FREE inside %u, the largest piece %u; outside %u\n", (unsigned)heap_caps_get_free_size(INSIDE),
           (unsigned)heap_caps_get_largest_free_block(INSIDE), (unsigned)heap_caps_get_free_size(OUTSIDE));
    calibrate();

#ifdef ONLY_WORK // for the emulator with the plug-in, which is slower
    run((part_t){ "work", 1, "Lua outside, no painting", .outside = true, .repaired = true, .form = IN_PLACE });
    run((part_t){ "work", 1, "Lua outside", .outside = true, .repaired = true, .painting = true, .form = IN_PLACE });
    enlarge();
    run((part_t){ "work", 1, "Lua outside, tidied up early", .outside = true, .repaired = true, .painting = true, .form = IN_PLACE, .pause = 130 });
    run((part_t){ "work", 1, "Lua inside, tidied up early", .outside = false, .repaired = true, .painting = true, .form = IN_PLACE, .pause = 130 });
    run((part_t){ "work", 2, "round, Lua outside", .outside = true, .repaired = true, .painting = true, .form = IN_PLACE });
    enlarge();
#else
    run((part_t){ "memory", .outside = true, .repaired = true });
    run((part_t){ "memory", .outside = true, .repaired = true, .form = IN_PLACE_WITH_LINES });
    run((part_t){ "memory", .outside = true, .repaired = true, .form = IN_PLACE });
    run((part_t){ "memory", .outside = true, .repaired = true, .form = IN_PLACE, .pause = 130 });
    run((part_t){ "memory", .outside = false, .repaired = true, .form = IN_PLACE, .pause = 130 });

    run((part_t){ "story", 1, .outside = true, .form = IN_PLACE });
    run((part_t){ "clocks", .outside = true, .form = IN_PLACE });
    run((part_t){ "clocks", .outside = true, .repaired = true, .form = IN_PLACE });
    run((part_t){ "story", 1, .outside = true, .repaired = true, .form = IN_PLACE });
    run((part_t){ "story", 2, .outside = true, .repaired = true, .form = IN_PLACE });

    run((part_t){ "work", 1, "steps of Lua", .outside = true, .repaired = true, .steps = true, .form = IN_PLACE });
    run((part_t){ "pictures", 1, .outside = true, .repaired = true, .painting = true, .form = IN_PLACE });
    run((part_t){ "pictures", 2, .outside = true, .repaired = true, .painting = true, .form = IN_PLACE });
#endif
    printf("TRIAL over\n");
}
