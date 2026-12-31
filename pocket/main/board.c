#include "board.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "esp_lcd_touch_cst816s.h"

// Wires and first commands are from Waveshare's packages (Apache 2.0):
// https://github.com/waveshareteam/Waveshare-ESP32-components, bsp/esp32_s3_touch_amoled_*
#define SAY(command, value) { command, (const uint8_t[]){ value }, 1, 0 }

static const co5300_lcd_init_cmd_t start_1_8[] = {
    SAY(0xFE, 0x00), SAY(0xC4, 0x80), SAY(0x3A, 0x55), SAY(0x35, 0x00), SAY(0x53, 0x20), SAY(0x51, 0xFF), SAY(0x63, 0xFF),
    { 0x11, NULL, 0, 100 }, { 0x29, NULL, 0, 0 },
};
static const co5300_lcd_init_cmd_t start_1_75[] = {
    SAY(0xFE, 0x20), SAY(0x19, 0x10), SAY(0x1C, 0xA0),
    SAY(0xFE, 0x00), SAY(0xC4, 0x80), SAY(0x3A, 0x55), SAY(0x35, 0x00), SAY(0x53, 0x20), SAY(0x51, 0xFF), SAY(0x63, 0xFF),
    { 0x11, NULL, 0, 600 }, { 0x29, NULL, 0, 0 },
};
#define START(list) .start = list, .start_count = sizeof(list) / sizeof(list[0])

static const board_t boards[] = {
    { .name = "1.8", .w = 368, .h = 448, .finger = 115, .corner = 64,
      .clock = 11, .reset = -1, .gap = 0, .gap_v2 = 16, START(start_1_8),
      .touch = TOUCH_OF_1_8, .touch_reset = -1, .sound_clock = 16 },
    { .name = "1.75", .w = 466, .h = 466, .finger = 94, .corner = 233,
      .clock = 38, .reset = 39, .gap = 6, .gap_v2 = 0, START(start_1_75),
      .touch = TOUCH_CST9217, .touch_reset = 40, .touch_turned = true, .sound_clock = 42 },
};

const board_t *board_named(const char *name)
{
    for (int i = 0; i < sizeof(boards) / sizeof(boards[0]); i++) {
        if (!strcmp(boards[i].name, name)) return &boards[i];
    }
    printf("board.c has no board called %s\n", name);
    abort();
}

i2c_master_bus_handle_t board_bus(void)
{
    static i2c_master_bus_handle_t bus;
    if (bus) return bus;
    const i2c_master_bus_config_t wires = {
        .i2c_port = 0, .sda_io_num = 15, .scl_io_num = 14, .clk_source = I2C_CLK_SRC_DEFAULT,
        .glitch_ignore_cnt = 7, .flags.enable_internal_pullup = true,
    };
    ESP_ERROR_CHECK(i2c_new_master_bus(&wires, &bus));
    return bus;
}

bool board_is_v2(void)
{
    static int version;
    if (!version) version = i2c_master_probe(board_bus(), ESP_LCD_TOUCH_IO_I2C_CST816S_ADDRESS, 100) == ESP_OK ? 2 : 1;
    return version == 2;
}
