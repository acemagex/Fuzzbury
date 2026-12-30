// Where a finished picture goes. CMakeLists.txt picks one of two:
// screen_amoled.c is the real screen, screen_log.c prints the picture for the emulator.
#pragma once
#include <stdint.h>
#include "board.h"

void screen_open(const board_t *board);

// Rows of the finished picture, as wide as the screen, from top to bottom.
// A pixel is RGB565 with the high byte first. Comes back when `pixels` may be written again.
void screen_send(int y, int rows, const uint16_t *pixels);
