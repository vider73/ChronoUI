# __NAME__ - a ChronoUI window app (from the chronoui plug-in's template).
#
#   cmake --workflow --preset windows-release     # Windows, Visual Studio 2022: configure + build + test
#   cmake --workflow --preset windows-gcc         # Windows, GCC (MinGW-w64) + Ninja
#   cmake --workflow --preset linux-release       # Linux, gcc + Ninja (SDL2 / Cairo / Pango)
#
# ChronoUI comes in as an installed CMake package, one per machine (the plug-in's
# `chronoui sdk` command puts it there): CHRONOUI_PREFIX (environment) if set, else
# %LOCALAPPDATA%/ChronoUI/sdk on Windows and ~/.local/chronoui on Linux.
# Layout: src/core.* is the logic (a static library, no UI, tested), src/main.cpp
# the window, tests/ the CTest tests.
cmake_minimum_required(VERSION 3.25)
project(__NAME__ VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
# Executables in <build>/bin (Visual Studio: <build>/bin/<Config>).
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)

if(DEFINED ENV{CHRONOUI_PREFIX})
    list(APPEND CMAKE_PREFIX_PATH "$ENV{CHRONOUI_PREFIX}")
endif()
if(WIN32)
    file(TO_CMAKE_PATH "$ENV{LOCALAPPDATA}/ChronoUI/sdk" _chronoui_default)
else()
    set(_chronoui_default "$ENV{HOME}/.local/chronoui")
endif()
list(APPEND CMAKE_PREFIX_PATH "${_chronoui_default}")
find_package(ChronoUI CONFIG QUIET)
if(NOT ChronoUI_FOUND)
    message(FATAL_ERROR "ChronoUI package not found (looked in: ${CMAKE_PREFIX_PATH}).\n"
        "Install it once per machine with the chronoui plug-in:  chronoui sdk\n"
        "(Windows: scripts/chronoui.ps1 sdk, Linux: scripts/chronoui.sh sdk),\n"
        "or set CHRONOUI_PREFIX to the folder of an installed ChronoUI package.")
endif()

if(MSVC)
    add_compile_options(/W4 /permissive- /utf-8 /EHsc)
    add_compile_definitions(UNICODE _UNICODE _CRT_SECURE_NO_WARNINGS)
else()
    add_compile_options(-Wall -Wextra)
endif()
if(MINGW)
    add_link_options(-static)   # GCC on Windows: libstdc++ and libgcc inside, no DLLs to ship
endif()

configure_file(src/version.h.in ${CMAKE_BINARY_DIR}/generated/version.h @ONLY)

add_library(${PROJECT_NAME}_core STATIC src/core.cpp src/core.hpp)
target_include_directories(${PROJECT_NAME}_core PUBLIC src ${CMAKE_BINARY_DIR}/generated)

# chronoui_add_app: a GUI exe on Windows (manifest), main() + fonts on Linux.
chronoui_add_app(${PROJECT_NAME} src/main.cpp)
target_link_libraries(${PROJECT_NAME} PRIVATE ${PROJECT_NAME}_core)

include(CTest)
if(BUILD_TESTING)
    add_executable(${PROJECT_NAME}_tests tests/test_core.cpp tests/check.hpp)
    target_link_libraries(${PROJECT_NAME}_tests PRIVATE ${PROJECT_NAME}_core)
    add_test(NAME core COMMAND ${PROJECT_NAME}_tests)
endif()
