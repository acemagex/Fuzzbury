# BOARD      a name from board.c; 1.8 if none is given
# SCREEN     amoled (the real one), or log: prints the picture, for the emulator
# CORE_TESTS ON: runs tests/core/ first
if(NOT BOARD)
  set(BOARD 1.8)
endif()
if(NOT SCREEN)
  set(SCREEN amoled)
endif()

# The rules are the very files of core/. They go into the program as text.
file(REAL_PATH ${CMAKE_CURRENT_LIST_DIR}/../.. repo)
file(GLOB texts ${repo}/core/*.lua)
list(APPEND texts ${repo}/pocket/main/life.lua)
if(CORE_TESTS)
  file(GLOB tests ${repo}/tests/core/*.lua ${repo}/tests/core/saves/*.txt)
  list(APPEND texts ${repo}/pocket/main/check.lua ${tests})
endif()

idf_component_register(
  SRCS main.c art.c board.c rules.c screen_${SCREEN}.c
  EMBED_TXTFILES ${texts}
  REQUIRES esp_lcd esp_driver_spi esp_driver_i2c esp_driver_gpio esp_psram esp_timer esp_hw_support heap)

# A list of these files for rules.c, so that a new file in core/ can't be forgotten.
set(names "")
set(rows "")
foreach(text ${texts})
  file(RELATIVE_PATH path ${repo} ${text})
  get_filename_component(name ${text} NAME)
  string(MAKE_C_IDENTIFIER ${name} id)
  string(APPEND names "extern const char text_${id}[] asm(\"_binary_${id}_start\");\n")
  string(APPEND rows "  { \"${path}\", text_${id} },\n")
endforeach()
file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/texts.h
  "${names}static const struct { const char *path, *text; } texts[] = {\n${rows}};\n")

# The same for the packed drawings, for art.c. They stay in the storage and are read there.
file(GLOB_RECURSE drawings ${repo}/build/pack/pocket/*.bin)
if(NOT drawings)
  message(FATAL_ERROR "There are no packed drawings: run node tools/art.js pack first")
endif()
set(names "")
set(rows "")
foreach(drawing ${drawings})
  file(RELATIVE_PATH path ${repo}/build/pack/pocket ${drawing})
  string(REGEX REPLACE "\\.bin$" "" path ${path})
  string(MAKE_C_IDENTIFIER "drawing_${path}" id)
  target_add_binary_data(${COMPONENT_LIB} ${drawing} BINARY RENAME_TO ${id} ALIGN 4)
  string(APPEND names "extern const uint8_t ${id}[];\n")
  string(APPEND rows "  { \"${path}\", ${id} },\n")
endforeach()
file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/drawings.h
  "${names}static const struct { const char *path; const uint8_t *data; } drawings[] = {\n${rows}};\n")

target_include_directories(${COMPONENT_LIB} PRIVATE ${CMAKE_CURRENT_BINARY_DIR})
target_compile_definitions(${COMPONENT_LIB} PRIVATE BOARD="${BOARD}")
if(CORE_TESTS)
  target_compile_definitions(${COMPONENT_LIB} PRIVATE CORE_TESTS=1)
endif()
