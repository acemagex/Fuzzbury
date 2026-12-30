#include "draw.h"

void draw_box(canvas_t *to, int x, int y, int w, int h, uint8_t colour)
{
    for (int b = y; b < y + h; b++) {
        for (int a = x; a < x + w; a++) {
            if (a >= 0 && b >= 0 && a < to->w && b < to->h) to->px[b * to->w + a] = colour;
        }
    }
}
