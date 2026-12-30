// The models of board. A new one is a new row in board.c, and nothing else changes,
// as long as the driver for the CO5300 fits its screen. For the 2.06 Waveshare uses another one.
#pragma once
#include <stdbool.h>
#include "esp_lcd_co5300.h"

typedef struct {
    const char *name;
    int w, h;       // of the real screen; we draw at half of it
    bool round;
    int clock;      // the wire that sets the pace of the screen
    int reset;      // the screen's reset wire; -1: it has none of its own
    int gap;        // columns of the screen's chip to the left of the picture
    int gap_v2;     // the same when the touch chip of the later version answers; 0: there is no such version
    const co5300_lcd_init_cmd_t *start; // what the screen's chip is told first
    int start_count;
} board_t;

// The one with this name. Stops when there is none.
const board_t *board_named(const char *name);
