// A plug-in for the emulator (QEMU, plug-ins of version 4): counts the processor's steps, and how often the chip
// would have had to wait for the storage or the memory outside. For that it keeps the ESP32-S3's two caches, as lists
// of what would lie in them. The emulator itself knows no caches.
//
//   -plugin libwork.so,mark=<address of trial_mark>,outside=<where the memory outside begins>,names=<what nm says>,to=<file>
//
// The program writes into trial_mark: 1 or 2 when a stretch of work begins, 0 when it ends, 3 to have the sums
// written into the file.
#include <glib.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <qemu-plugin.h>

QEMU_PLUGIN_EXPORT int qemu_plugin_version = 4;

// ---- A cache: sets of 8 lines, the one that wasn't used for the longest time gives way ----

#define WAYS 8
typedef struct {
    uint32_t line; // its address, 0 when empty
    uint64_t used;
    bool changed;
} line_t;
typedef struct {
    int sets, bytes; // of one line
    line_t lines[256][WAYS];
} cache_t;

static uint64_t now;

typedef enum { HIT, MISS, MISS_AND_WRITE } result_t;

static result_t look_up(cache_t *c, uint32_t address, bool store)
{
    uint32_t line = address / c->bytes * c->bytes;
    line_t *set = c->lines[address / c->bytes % c->sets], *oldest = set;
    for (int i = 0; i < WAYS; i++) {
        if (set[i].line == line) {
            set[i].used = ++now;
            set[i].changed |= store;
            return HIT;
        }
        if (set[i].used < oldest->used) oldest = &set[i];
    }
    result_t result = oldest->changed ? MISS_AND_WRITE : MISS;
    *oldest = (line_t){ line, ++now, store };
    return result;
}

// ---- Two chips at once: as ESP-IDF sets it up by itself, and with the largest caches it has ----

enum { CODE, CONSTANTS, OUTSIDE, WRITTEN, KINDS };
static struct {
    const char *name;
    cache_t code, data;
} chips[2] = {
    { "usual", { 16 * 1024 / 32 / WAYS, 32 }, { 32 * 1024 / 32 / WAYS, 32 } },
    { "largest", { 32 * 1024 / 32 / WAYS, 32 }, { 64 * 1024 / 64 / WAYS, 64 } },
};

typedef struct {
    uint64_t times, steps, most, reads_and_writes, missed[2][KINDS];
} sum_t;
static sum_t sums[3];
static int slot; // 0: nobody counts
static uint64_t steps_before;

static uint64_t mark = 1, outside = 0x3e000000;
static FILE *to;

// ---- Which function the steps of drawing belong to ----

typedef struct {
    uint32_t from;
    char name[60];
    uint64_t steps;
} function_t;
static function_t *functions;
static int known;

static int by_address(const void *a, const void *b)
{
    uint32_t x = ((const function_t *)a)->from, y = ((const function_t *)b)->from;
    return x < y ? -1 : x > y;
}

static int by_steps(const void *a, const void *b)
{
    uint64_t x = (*(function_t **)a)->steps, y = (*(function_t **)b)->steps;
    return x > y ? -1 : x < y;
}

static void read_names(const char *file)
{
    FILE *from = fopen(file, "r");
    if (!from) return;
    char line[2000], name[60], kind;
    unsigned address;
    while (fgets(line, sizeof(line), from)) {
        if (sscanf(line, "%x %c %59s", &address, &kind, name) != 3 || address < 0x40000000 || address >= 0x44000000 || name[0] == '.') continue;
        functions = g_realloc(functions, (known + 1) * sizeof(*functions));
        functions[known].from = address;
        functions[known].steps = 0;
        strcpy(functions[known++].name, name);
    }
    fclose(from);
    qsort(functions, known, sizeof(*functions), by_address);
}

static function_t *function_at(uint32_t address)
{
    int low = 0, high = known;
    while (high - low > 1) {
        int middle = (low + high) / 2;
        if (functions[middle].from <= address) low = middle; else high = middle;
    }
    return known && functions[low].from <= address ? &functions[low] : NULL;
}

static void write_functions(uint64_t times)
{
    function_t **order = g_malloc(known * sizeof(*order));
    for (int i = 0; i < known; i++) order[i] = &functions[i];
    qsort(order, known, sizeof(*order), by_steps);
    for (int i = 0; times && i < known && i < 30 && order[i]->steps; i++) fprintf(to, "  FUNCTION %" PRIu64 " %s\n", order[i]->steps / times, order[i]->name);
    for (int i = 0; i < known; i++) functions[i].steps = 0;
    g_free(order);
}

static void marked(int value)
{
    static int paused;
    if (value == 4 || value == 5) { // stop counting for a while, go on
        if (value == 4) paused = slot;
        slot = value == 5 ? paused : 0;
        return;
    }
    if (slot && value == 0) {
        sums[slot].times++;
        uint64_t took = sums[slot].steps - steps_before;
        if (took > sums[slot].most) sums[slot].most = took;
    }
    if (value == 3) {
        for (int s = 1; s < 3; s++) {
            fprintf(to, "SUM %d times %" PRIu64 " steps %" PRIu64 " most %" PRIu64 " data %" PRIu64, s, sums[s].times, sums[s].steps, sums[s].most, sums[s].reads_and_writes);
            for (int c = 0; c < 2; c++) {
                uint64_t *m = sums[s].missed[c];
                fprintf(to, " %s code %" PRIu64 " constants %" PRIu64 " outside %" PRIu64 " written %" PRIu64, chips[c].name, m[CODE], m[CONSTANTS], m[OUTSIDE], m[WRITTEN]);
            }
            fprintf(to, "\n");
        }
        write_functions(sums[2].times);
        fflush(to);
        memset(sums, 0, sizeof(sums));
    }
    slot = value == 1 || value == 2 ? value : 0;
    steps_before = sums[slot].steps;
}

// ---- What the emulator tells ----

typedef struct {
    function_t *function;
    int steps, lines;
    uint32_t line[]; // the code it runs through, in pieces of 32 bytes
} block_t;

static void ran(unsigned int cpu, void *about)
{
    const block_t *b = about;
    if (!slot) return;
    sums[slot].steps += b->steps;
    if (slot == 2 && b->function) b->function->steps += b->steps;
    for (int i = 0; i < b->lines; i++) {
        for (int c = 0; c < 2; c++) {
            if (look_up(&chips[c].code, b->line[i], false) != HIT) sums[slot].missed[c][CODE]++;
        }
    }
}

static void touched(unsigned int cpu, qemu_plugin_meminfo_t info, uint64_t address, void *unused)
{
    bool store = qemu_plugin_mem_is_store(info);
    if (address == mark && store) {
        marked(qemu_plugin_mem_get_value(info).data.u32);
        return;
    }
    if (!slot) return;
    sums[slot].reads_and_writes++;
    if (address < 0x3c000000 || address >= 0x3e000000) return;
    for (int c = 0; c < 2; c++) {
        result_t result = look_up(&chips[c].data, address, store);
        if (result == HIT) continue;
        sums[slot].missed[c][address < outside ? CONSTANTS : OUTSIDE]++;
        if (result == MISS_AND_WRITE) sums[slot].missed[c][WRITTEN]++;
    }
}

static void translated(qemu_plugin_id_t id, struct qemu_plugin_tb *tb)
{
    size_t count = qemu_plugin_tb_n_insns(tb);
    block_t *b = g_malloc0(sizeof(block_t) + 2 * count * sizeof(uint32_t)); // stays: the emulator may run it again at any time
    b->steps = count;
    b->function = function_at(qemu_plugin_tb_vaddr(tb));
    for (size_t i = 0; i < count; i++) {
        struct qemu_plugin_insn *insn = qemu_plugin_tb_get_insn(tb, i);
        uint64_t from = qemu_plugin_insn_vaddr(insn), last = from + qemu_plugin_insn_size(insn) - 1;
        for (uint64_t at = from / 32 * 32; at <= last; at += 32) {
            if (at < 0x42000000 || at >= 0x44000000) continue; // inside, or in the chip's own ROM
            if (!b->lines || b->line[b->lines - 1] != at) b->line[b->lines++] = at;
        }
        qemu_plugin_register_vcpu_mem_cb(insn, touched, QEMU_PLUGIN_CB_NO_REGS, QEMU_PLUGIN_MEM_RW, NULL);
    }
    qemu_plugin_register_vcpu_tb_exec_cb(tb, ran, QEMU_PLUGIN_CB_NO_REGS, b);
}

QEMU_PLUGIN_EXPORT int qemu_plugin_install(qemu_plugin_id_t id, const qemu_info_t *info, int count, char **words)
{
    to = stderr;
    for (int i = 0; i < count; i++) {
        if (!strncmp(words[i], "mark=", 5)) mark = strtoull(words[i] + 5, NULL, 0);
        else if (!strncmp(words[i], "outside=", 8)) outside = strtoull(words[i] + 8, NULL, 0);
        else if (!strncmp(words[i], "names=", 6)) read_names(words[i] + 6);
        else if (!strncmp(words[i], "to=", 3)) to = fopen(words[i] + 3, "w");
        else return -1;
    }
    if (!to) return -1;
    fprintf(to, "MARK at %" PRIx64 ", the memory outside from %" PRIx64 "\n", mark, outside);
    qemu_plugin_register_vcpu_tb_trans_cb(id, translated);
    return 0;
}
