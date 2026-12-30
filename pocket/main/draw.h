// What game/platform.lua lists under `draw`. It paints in art pixels, one byte for each, a number in the palette. Only a
// finished picture gets the screen's colours and size, on its way there.
#pragma once
#include <stdbool.h>
#include <stdint.h>

void draw_open(int w, int h); // the screen's size

bool draw_colour(const char *name, uint8_t *colour); // "cream", "cream+"; false when there is no such one

void draw_begin(uint8_t colour, int left, int top, int scale);
void draw_finish(void);
void draw_window(int x, int y, int w, int h);
void draw_no_window(void);
void draw_fill(uint8_t colour, int x, int y, int w, int h);
// These two give NULL, or what of it doesn't exist. Numbers and coats count from 1.
const char *draw_frame(const char *path, const char *age, int number, int coat, int x, int y);
const char *draw_text(uint8_t colour, const char *text, int x, int y);
