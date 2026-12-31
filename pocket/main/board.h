// The models of board. A new one is a new row in board.c, and nothing else changes,
// as long as the driver for the CO5300 fits its screen. For the 2.06 Waveshare uses another one.
#pragma once
#include <stdbool.h>
#include "driver/i2c_master.h"
#include "esp_lcd_co5300.h"

typedef struct {
    const char *name;
    int w, h;       // of the real screen, in pixels
    int finger;     // how many of them are 9 mm, the size of a fingertip
    int corner;     // the radius of the screen's round corners; half of its width when it is a circle
    int clock;      // the wire that sets the pace of the screen
    int reset;      // the screen's reset wire; -1: it has none of its own
    int gap;        // columns of the screen's chip to the left of the picture
    int gap_v2;     // the same when the touch chip of the later version answers; 0: there is no such version
    const co5300_lcd_init_cmd_t *start; // what the screen's chip is told first
    int start_count;
    enum { TOUCH_OF_1_8, TOUCH_CST9217 } touch; // which chip feels the finger
    int touch_reset;
    bool touch_turned; // it counts from the lower right corner
    int sound_clock;   // the wire that sets the pace of the sound chip
} board_t;

// The one with this name. Stops when there is none.
const board_t *board_named(const char *name);

// The two wires that the touch chip and the sound chip share.
#define BUS_SPEED 100000
i2c_master_bus_handle_t board_bus(void);
bool board_is_v2(void); // only the 1.8 has a second version, with another touch chip
