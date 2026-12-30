// What game/platform.lua lists under `disk`, in a part of the storage that belongs to the saves alone. Nothing here ever
// deletes it.
#pragma once
#include <stdbool.h>
#include <stddef.h>

void disk_open(void);
char *disk_read(const char *name, size_t *length); // to free() afterwards; NULL when there is none
const char *disk_write(const char *name, const char *text, size_t length); // NULL, or why not
