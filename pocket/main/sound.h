// What game/platform.lua lists under `sound`: plays the files that tools/sounds.js makes, all at once if need be.
#pragma once
#include <stdbool.h>
#include <stdint.h>

void sound_open(void);
bool sound_play(const char *name, float pitch); // false when there is no such sound
void sound_volume(bool music, float volume);    // from 0 to 1; music plays as long as it isn't 0

void sound_start(void);                    // from here on the speaker gets what sound_mix makes
bool sound_mix(int16_t *to, int count);    // the next samples; false when nothing sounds. For the task, and for tests
