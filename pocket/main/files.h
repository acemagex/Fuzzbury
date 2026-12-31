// The files that this program carries: the game, its drawings and its sounds. pocket/files.js puts them together, and they
// are read where they lie in the storage.
#pragma once
#include <stddef.h>

// "game/app.lua", "art/species/dog.bin", "sounds/coin.wav". Each begins at a multiple of 4. NULL when there is none.
const void *files_find(const char *name, size_t *size);
