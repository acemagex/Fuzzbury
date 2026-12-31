// The parts of a board that the player speaks with. CMakeLists.txt picks one of two: screen.c, touch.c and speaker.c are
// the real ones, emulator.c stands in for all three where there are none.
#pragma once
#include <stdbool.h>
#include <stdint.h>
#include "board.h"

void screen_open(const board_t *board);
// Rows of the finished picture, as wide as the screen, from top to bottom.
// A pixel is RGB565 with the high byte first. Comes back when `pixels` may be written again.
void screen_send(int y, int rows, const uint16_t *pixels);

void touch_open(const board_t *board);
bool touch_read(int *x, int *y); // whether a finger is there, and where on the screen

#define SPEAKER_RATE 22050 // samples in a second
void speaker_open(const board_t *board);
void speaker_write(const int16_t *samples, int count); // comes back when there is room for more
