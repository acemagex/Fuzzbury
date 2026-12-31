// What emulator.c can do beside standing in for the board's parts.
#pragma once
#include "parts.h"

void emulator_size(int w, int h);          // a screen of another size, since a test may turn it
uint16_t emulator_pixel(int x, int y);     // of the last picture: 5, 6 and 5 bits
void emulator_print(const char *name);     // the last picture, into the log
