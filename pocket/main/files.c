#include "files.h"
#include <assert.h>
#include <stdint.h>
#include <string.h>

extern const uint8_t files_bin[]; // see CMakeLists.txt; its form stands in pocket/files.js

typedef struct {
    char mark[4];
    uint32_t count;
    struct {
        uint32_t name, at, size;
    } list[];
} files_t;

const void *files_find(const char *name, size_t *size)
{
    const files_t *files = (const files_t *)files_bin;
    assert(!memcmp(files->mark, "FZF1", 4));
    int low = 0, high = (int)files->count - 1;
    while (low <= high) {
        int middle = (low + high) / 2;
        int order = strcmp(name, (const char *)files_bin + files->list[middle].name);
        if (!order) {
            if (size) *size = files->list[middle].size;
            return files_bin + files->list[middle].at;
        }
        if (order < 0) high = middle - 1;
        else low = middle + 1;
    }
    return NULL;
}
