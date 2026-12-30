// What game/platform.lua lists under `disk`, in a part of the storage that belongs to the saves alone. Nothing here ever
// deletes it.
#pragma once
#include <stdbool.h>
#include <stddef.h>

void disk_open(void);
// The size of a text, with the zero behind it, or 0 when there is none. Then `to` gets it, unless it is NULL.
size_t disk_read(const char *name, char *to, size_t room);
const char *disk_write(const char *name, const char *text, size_t length); // NULL, or why not
