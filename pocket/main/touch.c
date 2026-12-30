// The real touch chip. Never tried on a real board yet.
#include "esp_lcd_panel_io.h"
#include "esp_lcd_touch_cst816s.h"
#include "esp_lcd_touch_cst9217.h"
#include "esp_lcd_touch_ft5x06.h"
#include "esp_log.h"
#include "parts.h"

static esp_lcd_touch_handle_t chip;

void touch_open(const board_t *b)
{
    // A chip that sleeps doesn't answer until a finger comes. Their drivers would complain of it at every look.
    for (const char **name = (const char *[]){ "FT5x06", "CST816S", "CST9217", "lcd_panel.io.i2c", "i2c.master", NULL }; *name; name++) {
        esp_log_level_set(*name, ESP_LOG_NONE);
    }
    const esp_lcd_touch_config_t about = {
        .x_max = b->w, .y_max = b->h, .rst_gpio_num = b->touch_reset, .int_gpio_num = GPIO_NUM_NC,
        .flags = { .mirror_x = b->touch_turned, .mirror_y = b->touch_turned },
    };
    esp_lcd_panel_io_i2c_config_t wires = ESP_LCD_TOUCH_IO_I2C_FT5x06_CONFIG();
    esp_err_t (*open)(const esp_lcd_panel_io_handle_t, const esp_lcd_touch_config_t *, esp_lcd_touch_handle_t *) = esp_lcd_touch_new_i2c_ft5x06;
    if (b->touch == TOUCH_CST9217) {
        wires = (esp_lcd_panel_io_i2c_config_t)ESP_LCD_TOUCH_IO_I2C_CST9217_CONFIG();
        open = esp_lcd_touch_new_i2c_cst9217;
    } else if (board_is_v2()) {
        wires = (esp_lcd_panel_io_i2c_config_t)ESP_LCD_TOUCH_IO_I2C_CST816S_CONFIG();
        open = esp_lcd_touch_new_i2c_cst816s;
    }
    wires.scl_speed_hz = BUS_SPEED;
    esp_lcd_panel_io_handle_t io;
    ESP_ERROR_CHECK(esp_lcd_new_panel_io_i2c(board_bus(), &wires, &io));
    ESP_ERROR_CHECK(open(io, &about, &chip));
}

bool touch_read(int *x, int *y)
{
    esp_lcd_touch_point_data_t point;
    uint8_t count = 0;
    if (esp_lcd_touch_read_data(chip) != ESP_OK) return false;
    if (esp_lcd_touch_get_data(chip, &point, &count, 1) != ESP_OK || !count) return false;
    *x = point.x, *y = point.y;
    return true;
}
