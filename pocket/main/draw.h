// Painting at our own size, half of the screen's: one byte for each pixel, which is a number in the palette.
#pragma once
#include <stdint.h>

typedef struct {
    int w, h;
    uint8_t *px;
} canvas_t;

void draw_box(canvas_t *to, int x, int y, int w, int h, uint8_t colour);
