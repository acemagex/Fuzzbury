// The emulator has none of the boards' screens. So the picture goes into the log, and
// pocket/picture.js makes a PNG of it. "3:ffff" is three pixels of that colour, "=" the row above again.
#include "screen.h"
#include <stdio.h>
#include <string.h>

static const board_t *board;

void screen_open(const board_t *b)
{
    board = b;
}

void screen_send(int y, int rows, const uint16_t *pixels)
{
    int w = board->w;
    if (y == 0) printf("PICTURE %s %d %d %s\n", board->name, w, board->h, board->round ? "round" : "square");
    for (int r = 0; r < rows; r++) {
        const uint16_t *row = pixels + r * w;
        if (r > 0 && !memcmp(row, row - w, w * sizeof(*row))) {
            puts("=");
            continue;
        }
        for (int x = 0, run; x < w; x += run) {
            for (run = 1; x + run < w && row[x + run] == row[x]; run++) {}
            printf("%s%x:%04x", x ? " " : "", run, __builtin_bswap16(row[x]));
        }
        puts("");
    }
    if (y + rows == board->h) puts("PICTURE END");
}
