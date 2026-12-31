// The real speaker, with an ES8311 in front of it. Never tried on a real board yet.
// The wires that all boards share are here, the others in board.c. Settings as in Waveshare's packages.
#include <assert.h>
#include "driver/i2s_std.h"
#include "esp_codec_dev.h"
#include "esp_codec_dev_defaults.h"
#include "parts.h"

#define LOUDNESS 70 // of 100, for the game's own full volume. Nobody has heard it yet

static esp_codec_dev_handle_t speaker;

void speaker_open(const board_t *b)
{
    i2s_chan_handle_t channel;
    i2s_chan_config_t about = I2S_CHANNEL_DEFAULT_CONFIG(I2S_NUM_1, I2S_ROLE_MASTER);
    about.auto_clear = true; // silence, and not the last sounds again, when nothing new comes
    ESP_ERROR_CHECK(i2s_new_channel(&about, &channel, NULL));
    const i2s_std_config_t form = {
        .clk_cfg = I2S_STD_CLK_DEFAULT_CONFIG(SPEAKER_RATE),
        .slot_cfg = I2S_STD_PHILIPS_SLOT_DEFAULT_CONFIG(I2S_DATA_BIT_WIDTH_16BIT, I2S_SLOT_MODE_MONO),
        .gpio_cfg = { .mclk = b->sound_clock, .bclk = 9, .ws = 45, .dout = 8, .din = I2S_GPIO_UNUSED },
    };
    ESP_ERROR_CHECK(i2s_channel_init_std_mode(channel, &form));
    ESP_ERROR_CHECK(i2s_channel_enable(channel));

    audio_codec_i2s_cfg_t samples = { .port = I2S_NUM_1, .tx_handle = channel };
    audio_codec_i2c_cfg_t commands = { .port = 0, .addr = ES8311_CODEC_DEFAULT_ADDR, .bus_handle = board_bus(), .clock_speed_hz = BUS_SPEED };
    es8311_codec_cfg_t chip = {
        .ctrl_if = audio_codec_new_i2c_ctrl(&commands), .gpio_if = audio_codec_new_gpio(),
        .codec_mode = ESP_CODEC_DEV_WORK_MODE_DAC, .pa_pin = 46, .use_mclk = true,
        .hw_gain = { .pa_voltage = 5.0, .codec_dac_voltage = 3.3 },
    };
    esp_codec_dev_cfg_t both = {
        .dev_type = ESP_CODEC_DEV_TYPE_OUT, .codec_if = es8311_codec_new(&chip), .data_if = audio_codec_new_i2s_data(&samples),
    };
    speaker = esp_codec_dev_new(&both);
    assert(speaker);
    esp_codec_dev_sample_info_t rate = { .bits_per_sample = 16, .channel = 1, .sample_rate = SPEAKER_RATE };
    ESP_ERROR_CHECK(esp_codec_dev_open(speaker, &rate));
    ESP_ERROR_CHECK(esp_codec_dev_set_out_vol(speaker, LOUDNESS));
}

void speaker_write(const int16_t *samples, int count)
{
    esp_codec_dev_write(speaker, (void *)samples, count * sizeof(*samples));
}
