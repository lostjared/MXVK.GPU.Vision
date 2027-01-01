cmake_minimum_required(VERSION 3.20)
project(MXVK.GPU.Vision VERSION 3.0.0 LANGUAGES CXX C)
include(CTest)
option(BUILD_MIDI_MAP "Build the Qt6 MIDI mapping companion" OFF)

set(STAGE "${CMAKE_CURRENT_BINARY_DIR}/sources")
include(prepare.cmake)
# Keep the launcher, tests, Qt plugins and app-local DLLs together.
if(NOT CMAKE_RUNTIME_OUTPUT_DIRECTORY)
    set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}")
endif()
# The shared uninstall script expects the top-level install manifest.
configure_file("${legacy}/interface/cmake_uninstall.cmake.in" cmake_uninstall.cmake @ONLY)
add_custom_target(uninstall COMMAND "${CMAKE_COMMAND}" -P "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake")
add_subdirectory("${STAGE}/interface" gui)
if(BUILD_MIDI_MAP)
    add_subdirectory("${STAGE}/interface/midi-map" midi-map)
endif()
