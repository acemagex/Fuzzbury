# The trial for issue 68. build.sh builds it.
cmake_minimum_required(VERSION 3.22)
set(PROJECT_VER "trial")
include($ENV{IDF_PATH}/tools/cmake/project.cmake)
idf_build_set_property(MINIMAL_BUILD ON)
project(fuzzbury-trial)
