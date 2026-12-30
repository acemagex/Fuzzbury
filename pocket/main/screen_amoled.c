// The real screen. Never tried on a real board yet.
// The wires that all boards share are here, the others in board.c.
#include "screen.h"
#include <stdio.h>
#include "driver/i2c_master.h"
#include "driver/spi_master.h"
#include "esp_lcd_panel_io.h"
#include "esp_lcd_panel_ops.h"
#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"

static const board_t *board;
static esp_lcd_panel_handle_t panel;
static SemaphoreHandle_t sent;

static bool when_sent(esp_lcd_panel_io_handle_t io, esp_lcd_panel_io_event_data_t *event, void *context)
{
    BaseType_t wake = pdFALSE;
    xSemaphoreGiveFromISR(sent, &wake);
    return wake == pdTRUE;
}

// The 1.8 has a second version with another touch chip, whose picture sits further right.
static int gap(void)
{
    if (!board->gap_v2) return board->gap;
    i2c_master_bus_handle_t bus;
    const i2c_master_bus_config_t wires = {
        .i2c_port = 0, .sda_io_num = 15, .scl_io_num = 14, .clk_source = I2C_CLK_SRC_DEFAULT,
        .glitch_ignore_cnt = 7, .flags.enable_internal_pullup = true,
    };
    ESP_ERROR_CHECK(i2c_new_master_bus(&wires, &bus));
    bool v2 = i2c_master_probe(bus, 0x15, 100) == ESP_OK;
    printf("this is version %d of the board\n", v2 ? 2 : 1);
    i2c_del_master_bus(bus);
    return v2 ? board->gap_v2 : board->gap;
}

void screen_open(const board_t *b)
{
    board = b;
    sent = xSemaphoreCreateBinary();

    const spi_bus_config_t bus = CO5300_PANEL_BUS_QSPI_CONFIG(b->clock, 4, 5, 6, 7, b->w * 64 * sizeof(uint16_t));
    ESP_ERROR_CHECK(spi_bus_initialize(SPI2_HOST, &bus, SPI_DMA_CH_AUTO));
    esp_lcd_panel_io_handle_t io;
    const esp_lcd_panel_io_spi_config_t wires = CO5300_PANEL_IO_QSPI_CONFIG(12, when_sent, NULL);
    ESP_ERROR_CHECK(esp_lcd_new_panel_io_spi((esp_lcd_spi_bus_handle_t)SPI2_HOST, &wires, &io));

    co5300_vendor_config_t first = { .init_cmds = b->start, .init_cmds_size = b->start_count, .flags.use_qspi_interface = 1 };
    const esp_lcd_panel_dev_config_t chip = {
        .reset_gpio_num = b->reset, .rgb_ele_order = LCD_RGB_ELEMENT_ORDER_RGB, .bits_per_pixel = 16, .vendor_config = &first,
    };
    ESP_ERROR_CHECK(esp_lcd_new_panel_co5300(io, &chip, &panel));
    ESP_ERROR_CHECK(esp_lcd_panel_reset(panel));
    ESP_ERROR_CHECK(esp_lcd_panel_init(panel));
    ESP_ERROR_CHECK(esp_lcd_panel_set_gap(panel, gap(), 0));
    ESP_ERROR_CHECK(esp_lcd_panel_disp_on_off(panel, true));
}

void screen_send(int y, int rows, const uint16_t *pixels)
{
    ESP_ERROR_CHECK(esp_lcd_panel_draw_bitmap(panel, 0, y, board->w, y + rows, pixels));
    xSemaphoreTake(sent, portMAX_DELAY);
}
