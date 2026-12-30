file(REAL_PATH ${CMAKE_CURRENT_LIST_DIR}/../../.. repo)

idf_component_register(
  SRCS main.c ${repo}/pocket/main/art.c
  REQUIRES esp_psram esp_hw_support heap)

# All Lua files, as texts and compiled, from pocket/trial/gather.js.
foreach(part files code lines)
  target_add_binary_data(${COMPONENT_LIB} ${repo}/build/trial/${part}.bin BINARY RENAME_TO ${part} ALIGN 4)
endforeach()
if(ONLY_WORK)
  target_compile_definitions(${COMPONENT_LIB} PRIVATE ONLY_WORK=1)
endif()

# The packed drawings, as in pocket/main/CMakeLists.txt.
file(GLOB_RECURSE drawings ${repo}/build/pack/pocket/*.bin)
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
