#include "sound.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include "files.h"
#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"
#include "freertos/task.h"
#include "parts.h"

#define PIECE 256 // samples at once, 12 ms
#define VOICES 12
#define ONE 65536 // a whole sample; between two of them is counted in such parts

typedef struct {
    const int16_t *samples; // NULL: free
    uint32_t count, at, part, step;
    bool loops, resting;
} voice_t;

static voice_t voices[VOICES]; // the first one is the radio's
static float loudness[2];      // of sounds, and of music
static SemaphoreHandle_t mutex;
static TaskHandle_t task;

// The files have 44 bytes in front, then samples with 16 bits (tools/sounds.js).
static bool find(const char *name, voice_t *voice)
{
    char file[48];
    size_t size;
    snprintf(file, sizeof(file), "sounds/%s.wav", name);
    const uint8_t *wav = files_find(file, &size);
    if (!wav) return false;
    uint32_t rate = *(const uint32_t *)(wav + 24);
    *voice = (voice_t){ .samples = (const int16_t *)(wav + 44), .count = (size - 44) / 2, .step = (uint64_t)rate * ONE / SPEAKER_RATE };
    return true;
}

void sound_open(void)
{
    mutex = xSemaphoreCreateMutex();
    bool there = find("music", &voices[0]);
    assert(mutex && there);
    voices[0].loops = voices[0].resting = true;
}

static void begin(void) { xSemaphoreTake(mutex, portMAX_DELAY); }
static void end(void)
{
    xSemaphoreGive(mutex);
    if (task) xTaskNotifyGive(task);
}

bool sound_play(const char *name, float pitch)
{
    voice_t new;
    if (!find(name, &new)) return false;
    new.step = new.step * pitch + 0.5f;
    begin();
    if (loudness[0] > 0) {
        // The same sound begins anew. Else a free voice takes it, or the one that is nearest to its end.
        voice_t *best = &voices[1];
        for (voice_t *v = best; v < voices + VOICES; v++) {
            if (v->samples == new.samples) {
                best = v;
                break;
            }
            if (best->samples && (!v->samples || v->count - v->at < best->count - best->at)) best = v;
        }
        *best = new;
    }
    end();
    return true;
}

void sound_volume(bool music, float volume)
{
    begin();
    loudness[music] = powf(volume, 1.6f); // to the ear, half the volume is much less than half the strength
    if (music) voices[0].resting = volume <= 0;
    end();
}

bool sound_mix(int16_t *to, int count)
{
    static int32_t sum[PIECE];
    assert(count <= PIECE);
    memset(sum, 0, count * sizeof(*sum));
    bool any = false;
    begin();
    for (voice_t *v = voices; v < voices + VOICES; v++) {
        if (!v->samples || v->resting) continue;
        any = true;
        int32_t strength = loudness[v == voices] * ONE;
        for (int i = 0; i < count; i++) {
            if (v->at >= v->count) {
                if (!v->loops) {
                    v->samples = NULL;
                    break;
                }
                v->at -= v->count;
            }
            int32_t one = v->samples[v->at];
            if (v->part) { // between two samples
                int32_t next = v->at + 1 < v->count ? v->samples[v->at + 1] : v->loops ? v->samples[0] : 0;
                one += (int64_t)(next - one) * v->part >> 16;
            }
            sum[i] += (int64_t)one * strength >> 16;
            v->part += v->step;
            v->at += v->part >> 16;
            v->part &= ONE - 1;
        }
    }
    end();
    for (int i = 0; i < count; i++) to[i] = sum[i] > INT16_MAX ? INT16_MAX : sum[i] < INT16_MIN ? INT16_MIN : sum[i];
    return any;
}

// Sleeps while nothing sounds; the speaker is silent by itself then.
static void feed(void *unused)
{
    static int16_t piece[PIECE];
    for (;;) {
        if (sound_mix(piece, PIECE)) speaker_write(piece, PIECE);
        else ulTaskNotifyTake(pdTRUE, portMAX_DELAY);
    }
}

// On the other core, so that a long picture never makes a gap.
void sound_start(void) { xTaskCreatePinnedToCore(feed, "sound", 4096, NULL, 5, &task, 1); }
