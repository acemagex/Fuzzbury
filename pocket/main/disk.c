// Espressif's own store for small things, NVS. It writes the new text beside the old one and only then lets go of the
// old one. So whenever the power goes, one of the two is there.
#include "disk.h"
#include <stdio.h>
#include <string.h>
#include "nvs.h"
#include "nvs_flash.h"

static nvs_handle_t store;
static esp_err_t broken; // once something could not be read, nothing is written any more: the save may still be there

void disk_open(void)
{
    broken = nvs_flash_init_partition("saves");
    if (!broken) broken = nvs_open_from_partition("saves", "saves", NVS_READWRITE, &store);
    if (broken) printf("DISK can't be read: %s. Nothing in it is changed\n", esp_err_to_name(broken));
}

// A name there has 15 letters at most, so ".txt" stays away.
static const char *key(const char *name, char *to)
{
    size_t length = strcspn(name, ".");
    if (length > 15 || strcmp(name + length, ".txt")) return NULL;
    memcpy(to, name, length);
    to[length] = 0;
    return to;
}

size_t disk_read(const char *name, char *to, size_t room)
{
    char short_name[16];
    if (broken || !key(name, short_name)) return 0;
    size_t size = room;
    esp_err_t result = nvs_get_blob(store, short_name, to, &size);
    if (result == ESP_ERR_NVS_NOT_FOUND) return 0;
    if (result) {
        printf("DISK %s can't be read: %s\n", name, esp_err_to_name(result));
        broken = result;
        return 0;
    }
    return size;
}

const char *disk_write(const char *name, const char *text, size_t length)
{
    char short_name[16];
    if (broken) return esp_err_to_name(broken);
    if (!key(name, short_name)) return "a name that this disk can't have";
    // With the zero behind it, so that an empty text is something too.
    esp_err_t result = nvs_set_blob(store, short_name, text, length + 1);
    if (!result) result = nvs_commit(store);
    return result ? esp_err_to_name(result) : NULL;
}
