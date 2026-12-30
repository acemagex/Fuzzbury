# The player for pocket boards. How to build it: knowledge/technical/pocket-boards.md
cmake_minimum_required(VERSION 3.22)
set(PROJECT_VER "test")
include($ENV{IDF_PATH}/tools/cmake/project.cmake)
idf_build_set_property(MINIMAL_BUILD ON) # only the parts that are used
project(fuzzbury-pocket)
