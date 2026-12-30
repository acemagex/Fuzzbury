// Espressif's own store for small things, NVS. It means to write a new text beside the old one and only then to let go of
// the old one. But v6.1.1 can lose both when the power goes in between (pocket/halfway.js). So each text has two places
// here, one in each of two namespaces. Writing goes to the older one, and the higher number counts.
//
// What lies in a place is the text, a zero, so that an empty text is something too, and the number.
#include "disk.h"
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "nvs.h"
#include "nvs_flash.h"

#define BEHIND (1 + sizeof(uint32_t)) // the zero and the number

static nvs_handle_t places[2];
static esp_err_t broken; // once something could not be read, nothing is written any more: the save may still be there

void disk_open(void)
{
    broken = nvs_flash_init_partition("saves");
    if (!broken) broken = nvs_open_from_partition("saves", "one", NVS_READWRITE, &places[0]);
    if (!broken) broken = nvs_open_from_partition("saves", "two", NVS_READWRITE, &places[1]);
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

// What lies in one place, or NULL.
static char *look(int place, const char *key, size_t *length, uint32_t *number)
{
    size_t size;
    char *text = NULL;
    esp_err_t result = nvs_get_blob(places[place], key, NULL, &size);
    if (!result && !(text = malloc(size))) result = ESP_ERR_NO_MEM;
    if (!result) result = nvs_get_blob(places[place], key, text, &size);
    if (!result && size < BEHIND) result = ESP_ERR_INVALID_SIZE;
    if (!result) {
        *length = size - BEHIND;
        memcpy(number, text + size - sizeof(*number), sizeof(*number));
        return text;
    }
    free(text);
    if (result != ESP_ERR_NVS_NOT_FOUND) {
        printf("DISK %s can't be read: %s\n", key, esp_err_to_name(result));
        broken = result;
    }
    return NULL;
}

// The newer of the two, or NULL. Without one `number` is 0.
static char *newest(const char *key, int *place, size_t *length, uint32_t *number)
{
    size_t lengths[2] = { 0, 0 };
    uint32_t numbers[2] = { 0, 0 };
    char *texts[2] = { look(0, key, &lengths[0], &numbers[0]), look(1, key, &lengths[1], &numbers[1]) };
    *place = numbers[1] > numbers[0];
    *length = lengths[*place];
    *number = numbers[*place];
    free(texts[1 - *place]);
    return texts[*place];
}

char *disk_read(const char *name, size_t *length)
{
    char short_name[16];
    int place;
    uint32_t number;
    if (broken || !key(name, short_name)) return NULL;
    return newest(short_name, &place, length, &number);
}

const char *disk_write(const char *name, const char *text, size_t length)
{
    char short_name[16];
    int newer;
    size_t its_length;
    uint32_t number;
    if (broken) return esp_err_to_name(broken);
    if (!key(name, short_name)) return "a name that this disk can't have";
    free(newest(short_name, &newer, &its_length, &number));
    if (broken) return esp_err_to_name(broken);
    number++;

    char *all = malloc(length + BEHIND);
    if (!all) return esp_err_to_name(ESP_ERR_NO_MEM);
    memcpy(all, text, length);
    all[length] = 0;
    memcpy(all + length + 1, &number, sizeof(number));
    esp_err_t result = nvs_set_blob(places[1 - newer], short_name, all, length + BEHIND);
    if (!result) result = nvs_commit(places[1 - newer]);
    free(all);
    return result ? esp_err_to_name(result) : NULL;
}
