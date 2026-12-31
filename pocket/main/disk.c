// Espressif's own store for small things, NVS. It means to write a new text beside the old one and only then to let go of
// the old one. But v6.1.1 can lose both when the power goes in between (pocket/damage.js). So each text has two places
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
#define TRIES 3

typedef struct {
    char *text; // NULL when there is none, or when it can't be read
    size_t length;
    uint32_t number;
    esp_err_t why; // it can't be read
} version_t;

static nvs_handle_t places[2];
static esp_err_t closed; // the store couldn't be opened. Then nothing can be read and nothing is written

void disk_open(void)
{
    closed = nvs_flash_init_partition("saves");
    if (!closed) closed = nvs_open_from_partition("saves", "one", NVS_READWRITE, &places[0]);
    if (!closed) closed = nvs_open_from_partition("saves", "two", NVS_READWRITE, &places[1]);
    if (closed) printf("DISK can't be opened: %s. Nothing in it is changed\n", esp_err_to_name(closed));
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

// What lies in one place. Of a damaged text the store first erases the bytes, says that there is none, fails the next time,
// and erases the rest. Only then is there really none. So it is asked again.
static version_t look(int place, const char *key)
{
    version_t it = { 0 };
    for (int tries = 0; tries < TRIES; tries++) {
        size_t size;
        it.why = nvs_get_blob(places[place], key, NULL, &size);
        if (it.why == ESP_ERR_NVS_NOT_FOUND) {
            if (tries) printf("DISK %s was damaged in one of its two places\n", key);
            it.why = ESP_OK;
            return it;
        }
        if (it.why) continue;
        it.text = malloc(size);
        it.why = it.text ? nvs_get_blob(places[place], key, it.text, &size) : ESP_ERR_NO_MEM;
        if (!it.why && size < BEHIND) it.why = ESP_ERR_INVALID_SIZE;
        if (!it.why) {
            it.length = size - BEHIND;
            memcpy(&it.number, it.text + size - sizeof(it.number), sizeof(it.number));
            return it;
        }
        free(it.text);
        it.text = NULL;
    }
    printf("DISK %s can't be read: %s\n", key, esp_err_to_name(it.why));
    return it;
}

char *disk_read(const char *name, size_t *length, const char **why)
{
    char short_name[16];
    *why = NULL;
    if (!key(name, short_name)) return NULL;
    if (closed) {
        *why = esp_err_to_name(closed);
        return NULL;
    }
    version_t one = look(0, short_name), two = look(1, short_name);
    if (one.why || two.why) { // the one that can't be read may be the newer
        free(one.text);
        free(two.text);
        *why = esp_err_to_name(one.why ? one.why : two.why);
        return NULL;
    }
    version_t newer = two.number > one.number ? two : one;
    free(newer.text == two.text ? one.text : two.text);
    *length = newer.length;
    return newer.text;
}

const char *disk_write(const char *name, const char *text, size_t length)
{
    char short_name[16];
    if (closed) return esp_err_to_name(closed);
    if (!key(name, short_name)) return "a name that this disk can't have";
    version_t one = look(0, short_name), two = look(1, short_name);
    free(one.text);
    free(two.text);
    if (one.why == ESP_ERR_NO_MEM || two.why == ESP_ERR_NO_MEM) return esp_err_to_name(ESP_ERR_NO_MEM);
    // Over the one that can't be read, which makes it whole, else over the older.
    int place = one.why ? 0 : two.why ? 1 : two.number < one.number;
    uint32_t number = (one.number > two.number ? one.number : two.number) + 1;

    char *all = malloc(length + BEHIND);
    if (!all) return esp_err_to_name(ESP_ERR_NO_MEM);
    memcpy(all, text, length);
    all[length] = 0;
    memcpy(all + length + 1, &number, sizeof(number));
    esp_err_t result = nvs_set_blob(places[place], short_name, all, length + BEHIND);
    if (!result) result = nvs_commit(places[place]);
    free(all);
    return result ? esp_err_to_name(result) : NULL;
}
