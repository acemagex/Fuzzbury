// ONLY FOR ISSUE 68, never on main: what look.lua needs beside the lab of pocket/main/tests.c. look.sh puts it in there.
#include "esp_cpu.h"

volatile uint32_t trial_mark; // for work.c: 1 update, 2 draw, 0 over, 3 write the sums down, 4 stop counting, 5 go on

typedef struct {
    int times;
    uint32_t most;
    uint64_t cycles;
} slot_t;
static slot_t slots[2];

static int on_slot(lua_State *L)
{
    slot_t *s = &slots[luaL_checkstring(L, 1)[0] == 'd'];
    int arguments = lua_gettop(L) - 2;
    trial_mark = 1 + (s - slots);
    uint32_t start = esp_cpu_get_cycle_count();
    lua_call(L, arguments, 0);
    uint32_t took = esp_cpu_get_cycle_count() - start;
    trial_mark = 0;
    s->times++;
    s->cycles += took;
    if (took > s->most) s->most = took;
    return 0;
}

static int on_report(lua_State *L)
{
    trial_mark = 3;
    for (int i = 0; i < 2; i++) {
        if (!slots[i].times) continue;
        printf("WORK %s | %s | %d times\n", luaL_checkstring(L, 1), i ? "draw" : "update", slots[i].times);
        slots[i] = (slot_t){ 0 };
    }
    return 0;
}
