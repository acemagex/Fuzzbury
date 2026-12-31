// The emulator has neither the boards' screens nor their touch or sound chips. This stands in for all three: it keeps the
// last picture, prints it into the log when somebody asks, and reads fingers from what is written to the board.
//
//   down 120 300      a finger touches the screen, or has moved there
//   up                it is gone
//   picture <name>    the last picture goes into the log. "3:ffff" is three pixels of that colour, "=" the row above again.
//                     pocket/picture.js makes a PNG of it
#include "emulator.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "esp_heap_caps.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

// ---- The screen ----

static int width, height;
static uint16_t *picture;

void emulator_size(int w, int h)
{
    width = w, height = h;
    heap_caps_free(picture);
    picture = heap_caps_calloc(w * h, sizeof(*picture), MALLOC_CAP_SPIRAM);
    assert(picture);
}

void screen_open(const board_t *board) { emulator_size(board->w, board->h); }

void screen_send(int y, int rows, const uint16_t *pixels) { memcpy(picture + y * width, pixels, rows * width * sizeof(*pixels)); }

uint16_t emulator_pixel(int x, int y) { return __builtin_bswap16(picture[y * width + x]); }

void emulator_print(const char *name)
{
    printf("PICTURE %d %d %s\n", width, height, name);
    for (int y = 0; y < height; y++) {
        const uint16_t *row = picture + y * width;
        if (y > 0 && !memcmp(row, row - width, width * sizeof(*row))) {
            puts("=");
            continue;
        }
        for (int x = 0, run; x < width; x += run) {
            for (run = 1; x + run < width && row[x + run] == row[x]; run++) {}
            printf("%s%x:%04x", x ? " " : "", run, __builtin_bswap16(row[x]));
        }
        puts("");
    }
    puts("PICTURE END");
}

// ---- The finger ----

void touch_open(const board_t *board) {}

bool touch_read(int *x, int *y)
{
    static char line[80];
    static int length, at_x, at_y;
    static bool down;
    char c;
    while (read(STDIN_FILENO, &c, 1) == 1) {
        if (c != '\n') {
            if (length < sizeof(line) - 1) line[length++] = c;
            continue;
        }
        line[length] = 0;
        length = 0;
        if (sscanf(line, "down %d %d", &at_x, &at_y) == 2) down = true;
        else if (!strcmp(line, "up")) down = false;
        else if (!strncmp(line, "picture ", 8)) emulator_print(line + 8);
        else if (*line) printf("the emulator doesn't know: %s\n", line);
        break; // one at a time, so that the game sees a finger that comes and goes at once
    }
    *x = at_x, *y = at_y;
    return down;
}

// ---- The speaker ----

void speaker_open(const board_t *board) {}

// Takes as long as the real one, and tells when it begins to sound after it was silent for a moment.
void speaker_write(const int16_t *samples, int count)
{
    static TickType_t free_at;
    static bool told;
    static int owed; // in samples, since a tick is no whole number of them
    TickType_t now = xTaskGetTickCount();
    if (now > free_at + pdMS_TO_TICKS(200)) told = false;
    if (now > free_at) free_at = now;
    for (int i = 0; i < count && !told; i++) {
        if (abs(samples[i]) < 1000) continue;
        puts("SPEAKER plays");
        told = true;
    }
    owed += count;
    int ticks = owed / (SPEAKER_RATE / configTICK_RATE_HZ);
    owed -= ticks * (SPEAKER_RATE / configTICK_RATE_HZ);
    free_at += ticks;
    if ((int)(free_at - now) > 4) vTaskDelay(free_at - now - 4);
}
