# BOARD    a name from board.c; 1.8 if none is given
# EMULATOR ON: emulator.c takes the place of the board's screen, touch and sound chips
# TESTS    ON: runs pocket/tests.lua instead of the game; only with EMULATOR
if(NOT BOARD)
  set(BOARD 1.8)
endif()
set(parts screen.c touch.c speaker.c)
if(EMULATOR)
  set(parts emulator.c)
endif()
set(files files)
if(TESTS)
  list(APPEND parts tests.c)
  set(files files-tests)
endif()

idf_component_register(
  SRCS main.c platform.c files.c draw.c sound.c disk.c board.c ${parts}
  REQUIRES esp_lcd esp_driver_spi esp_driver_i2c esp_driver_i2s esp_driver_gpio esp_psram esp_timer esp_hw_support heap nvs_flash)

# The game with its drawings and sounds, in one piece. It stays in the storage and is read there.
file(REAL_PATH ${CMAKE_CURRENT_LIST_DIR}/../../build/pocket/${files}.bin game)
if(NOT EXISTS ${game})
  message(FATAL_ERROR "There is no ${game}: pocket/files.js makes it")
endif()
target_add_binary_data(${COMPONENT_LIB} ${game} BINARY RENAME_TO files_bin ALIGN 4)

target_compile_definitions(${COMPONENT_LIB} PRIVATE BOARD="${BOARD}")
if(TESTS)
  target_compile_definitions(${COMPONENT_LIB} PRIVATE TESTS=1)
endif()
