cmake_minimum_required(VERSION 3.21)

# --- Auto-detect vcpkg toolchain ----------------------------------------
# Has to come BEFORE project(): CMake only reads CMAKE_TOOLCHAIN_FILE on the
# first project() call. The framework needs nothing from vcpkg; ClaudeMM does.
if(NOT CMAKE_TOOLCHAIN_FILE)
    foreach(_vcpkg_root "C:/vcpkg" "C:/dev/vcpkg" "$ENV{VCPKG_ROOT}")
        if(EXISTS "${_vcpkg_root}/scripts/buildsystems/vcpkg.cmake")
            set(CMAKE_TOOLCHAIN_FILE "${_vcpkg_root}/scripts/buildsystems/vcpkg.cmake"
                CACHE STRING "vcpkg toolchain (auto-detected)" FORCE)
            message(STATUS "Using vcpkg toolchain: ${CMAKE_TOOLCHAIN_FILE}")
            break()
        endif()
    endforeach()
endif()

# The version of a release: tools/package.py names the downloads after it, the
# CI checks it against the tag, and find_package(ChronoUI 2.1) compares it.
project(ChronoUIProject VERSION 2.1 LANGUAGES CXX)

set_property(GLOBAL PROPERTY USE_FOLDERS ON)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_custom_target(SolutionItems SOURCES README.md CLAUDE.md docs/EXAMPLES.md docs/WIDGETS.md)
set_target_properties(SolutionItems PROPERTIES FOLDER "Solution Items")

include_directories(${CMAKE_CURRENT_SOURCE_DIR}/include)

if(MSVC)
    # /utf-8   the sources are UTF-8 (wide literals with an em dash otherwise decode as garbage)
    # /bigobj  header-only apps pull in many inline templates and pass the COFF section cap
    # /MP      compile the .cpp files within a project in parallel; MSBuild's /m does it across projects
    # /MP is mutually exclusive with /ZI (Edit-and-Continue); we build from the command line
    # and keep plain /Zi.
    add_compile_options(/W4 /permissive- /utf-8 /bigobj /MP /D_CRT_SECURE_NO_WARNINGS)
endif()
if(WIN32)
    add_compile_definitions(UNICODE _UNICODE)
endif()

# ---------------------------------------------------------
# The framework is headers: include/V*.hpp on top of ChronoController.hpp
# (the D2D / DWrite / WIC factories). ChronoUI::Virtual is the target another
# project links to get the include path; there is nothing to build.
#
#     add_subdirectory(path/to/ChronoUI chronoui)
#     target_link_libraries(MyApp PRIVATE ChronoUI::Virtual)
# ---------------------------------------------------------
add_library(chronoui_virtual INTERFACE)
add_library(ChronoUI::Virtual ALIAS chronoui_virtual)
target_include_directories(chronoui_virtual INTERFACE
    $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include> $<INSTALL_INTERFACE:include>)
target_compile_features(chronoui_virtual INTERFACE cxx_std_17)
set_target_properties(chronoui_virtual PROPERTIES EXPORT_NAME Virtual)   # ChronoUI::Virtual when installed too

# --- Linux -------------------------------------------------------------------
# The headers stay the same: include/platform/linux answers <windows.h>,
# <d2d1.h>, <dwrite.h>, <wincodec.h> and <wrl/client.h> with the Win32 / D2D /
# DirectWrite / WIC subset ChronoUI uses, on SDL2, Cairo, Pango and stb_image.
# Those are the port's dependencies, found through pkg-config; Windows still
# needs nothing beyond the SDK.
if(NOT WIN32)
    find_package(PkgConfig REQUIRED)
    pkg_check_modules(CHRONOUI_LINUX REQUIRED IMPORTED_TARGET sdl2 cairo pangocairo pangoft2 fontconfig)
    target_include_directories(chronoui_virtual BEFORE INTERFACE
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/include/platform/linux> $<INSTALL_INTERFACE:include/platform/linux>)
    target_link_libraries(chronoui_virtual INTERFACE PkgConfig::CHRONOUI_LINUX)
    # The headers' `#pragma comment(lib)` is MSVC's linker hint (pkg-config does
    # that job here), and one-line `if (x) a; b;` is the house style.
    target_compile_options(chronoui_virtual INTERFACE -Wno-unknown-pragmas -Wno-misleading-indentation)
endif()

# --- GCC on Windows (MinGW-w64) ----------------------------------------------
# The real Windows headers again, MinGW-w64's instead of the SDK's. What MSVC
# takes for granted (the Windows 10 API level, the libraries behind `#pragma
# comment(lib)`, the manifest, wWinMain) is in cmake/ChronoUIMinGW.cmake.
# legacy/, JLToys and ClaudeMM stay Visual Studio only.
if(MINGW)
    include(cmake/ChronoUIMinGW.cmake)
    chronoui_mingw_headers(chronoui_virtual BUILD_ONLY)
endif()

if(NOT MSVC)
    # Same layout as the Visual Studio build: <build>/<Config>/<exe> next to <Config>/assets.
    if(NOT CMAKE_BUILD_TYPE)
        set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
    endif()
    set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/$<CONFIG>)
endif()

option(CHRONOUI_BUILD_EXAMPLES "Build the examples (and the side apps when their folders are present)" ON)
option(CHRONOUI_LEGACY "Build the older DLL model in legacy/: ChronoUI.dll, the cw.* widgets, their demos" ON)

# Every example is a GUI app and wants the Common-Controls v6 manifest so the
# native dialogs pick up the modern theme. legacy/ reads this too.
if(MSVC)
    set(CHRONOUI_MANIFEST
        " /MANIFESTDEPENDENCY:\"type='win32' name='Microsoft.Windows.Common-Controls'"
        " version='6.0.0.0' processorArchitecture='*'"
        " publicKeyToken='6595b64144ccf1df' language='*'\"")
    string(JOIN "" CHRONOUI_MANIFEST ${CHRONOUI_MANIFEST})
endif()

# The assets (the sample image) land next to the executables so the examples
# resolve them as <exe_dir>/assets/<file> whatever the working directory.
# One staging target, not one post-build per exe: N parallel copies of the
# same tree into the same place raced under MSBuild /m.
if(WIN32)
    set(_assets_exclude -DEXCLUDE=^fonts/)   # the Linux port's icon fonts; Windows draws icons with Segoe MDL2 Assets
endif()
add_custom_target(chronoui_assets
    COMMAND ${CMAKE_COMMAND} ${_assets_exclude}
            -DSRC=${CMAKE_CURRENT_SOURCE_DIR}/assets
            -DDST=${CMAKE_BINARY_DIR}/$<CONFIG>/assets
            -P ${CMAKE_CURRENT_SOURCE_DIR}/cmake/StageAssets.cmake
    COMMENT "Staging assets next to the executables"
    VERBATIM
)
set_target_properties(chronoui_assets PROPERTIES FOLDER "Examples")

# --- Installed package --------------------------------------------------------
# `cmake --install <build> --prefix <dir>` puts the headers, the Linux entry
# point and icon fonts, and a CMake package there, so another project can do
#
#     find_package(ChronoUI CONFIG REQUIRED)        # CMAKE_PREFIX_PATH=<dir>
#     chronoui_add_app(MyApp main.cpp)              # or link ChronoUI::Virtual
#
# Only when ChronoUI is the top-level project: a consumer that pulls it in with
# add_subdirectory installs nothing of ours.
option(CHRONOUI_INSTALL "Generate the install rules (headers + CMake package)" ${PROJECT_IS_TOP_LEVEL})
if(CHRONOUI_INSTALL)
    include(GNUInstallDirs)
    include(CMakePackageConfigHelpers)
    set(CHRONOUI_INSTALL_CMAKEDIR ${CMAKE_INSTALL_LIBDIR}/cmake/ChronoUI)
    set(CHRONOUI_INSTALL_SHAREDIR ${CMAKE_INSTALL_DATADIR}/ChronoUI)
    install(TARGETS chronoui_virtual EXPORT ChronoUITargets)
    install(EXPORT ChronoUITargets NAMESPACE ChronoUI:: DESTINATION ${CHRONOUI_INSTALL_CMAKEDIR})
    install(DIRECTORY include/ DESTINATION include)                  # V*.hpp + platform/linux
    install(FILES src/platform/linux_main.cpp DESTINATION ${CHRONOUI_INSTALL_SHAREDIR})
    install(DIRECTORY assets/fonts DESTINATION ${CHRONOUI_INSTALL_SHAREDIR}/assets)
    configure_package_config_file(cmake/ChronoUIConfig.cmake.in
        ${CMAKE_CURRENT_BINARY_DIR}/ChronoUIConfig.cmake
        INSTALL_DESTINATION ${CHRONOUI_INSTALL_CMAKEDIR}
        PATH_VARS CHRONOUI_INSTALL_SHAREDIR)
    write_basic_package_version_file(${CMAKE_CURRENT_BINARY_DIR}/ChronoUIConfigVersion.cmake
        COMPATIBILITY SameMajorVersion ARCH_INDEPENDENT)     # headers: any architecture
    install(FILES ${CMAKE_CURRENT_BINARY_DIR}/ChronoUIConfig.cmake ${CMAKE_CURRENT_BINARY_DIR}/ChronoUIConfigVersion.cmake
        DESTINATION ${CHRONOUI_INSTALL_CMAKEDIR})
    # Whoever installs: one package serves the MSVC and the GCC projects of a Windows PC.
    install(FILES cmake/ChronoUIMinGW.cmake cmake/chronoui_app.rc cmake/chronoui_app.manifest
            DESTINATION ${CHRONOUI_INSTALL_CMAKEDIR})
endif()

# The DLL model lives in legacy/ and only in this checkout (see legacy/README.md).
if(MSVC AND CHRONOUI_LEGACY AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/legacy/CMakeLists.txt")
    add_subdirectory(legacy)
endif()

if(NOT CHRONOUI_BUILD_EXAMPLES)
    return()
endif()

# ---------------------------------------------------------
# The examples: one source file each, headers only, no DLL of ours. The SDK
# libraries come in through #pragma comment(lib) in the headers.
# VirtualShowcase is the guided tour; the rest each teach one thing
# (docs/EXAMPLES.md). Adding one = a new .cpp and a name in this list.
# ---------------------------------------------------------
set(CHRONOUI_VIRTUAL_EXAMPLES
    VirtualHello VirtualShowcase Dashboard Kanban Controls Form Table Gallery Bounce Settings Mail Photos Catalog Booking)
foreach(_ex ${CHRONOUI_VIRTUAL_EXAMPLES})
    add_executable(${_ex} WIN32 src/examples/${_ex}.cpp)
    target_link_libraries(${_ex} PRIVATE ChronoUI::Virtual)
    if(NOT WIN32)
        target_sources(${_ex} PRIVATE src/platform/linux_main.cpp)   # main() -> wWinMain()
    endif()
    set_target_properties(${_ex} PROPERTIES FOLDER "Examples")
    if(MSVC)
        set_property(TARGET ${_ex} PROPERTY WIN32_EXECUTABLE TRUE)
        set_property(TARGET ${_ex} APPEND_STRING PROPERTY LINK_FLAGS "${CHRONOUI_MANIFEST}")
        # Static CRT: the exe runs on a machine without the Visual C++ redistributable
        # (the release zip is the exes and nothing else).
        set_property(TARGET ${_ex} PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
    elseif(MINGW)
        chronoui_mingw_app(${_ex})
    endif()
endforeach()
foreach(_ex VirtualHello Catalog Booking)     # the ones that load a file from assets/
    add_dependencies(${_ex} chronoui_assets)
endforeach()
if(NOT WIN32)                                  # on Linux every example reads assets/fonts
    foreach(_ex ${CHRONOUI_VIRTUAL_EXAMPLES})
        add_dependencies(${_ex} chronoui_assets)
    endforeach()
endif()

# --- The side apps -----------------------------------------------------------
# JLToys (a tray of desktop toys) and ClaudeMM (a Claude Code session
# organiser) live here as proof the framework carries real UI. Their sources
# stay out of the public tree (tools/sync_public.py), so each is built only
# when its folder is present, and by Visual Studio only (JLToys is C++/WinRT;
# neither has been tried with GCC). ClaudeMM also needs nlohmann/json.
if(MSVC AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/JLToys/CMakeLists.txt")
    add_subdirectory(JLToys)
endif()
if(MSVC AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/ClaudeMM/CMakeLists.txt")
    find_package(nlohmann_json QUIET)
    if(nlohmann_json_FOUND)
        add_subdirectory(ClaudeMM)
    else()
        message(STATUS "Skipping ClaudeMM (needs nlohmann-json — "
                       "vcpkg install nlohmann-json:x64-windows).")
    endif()
endif()
# ClaudeMM on Linux: the same ClaudeMM.cpp (list, map, inspector, web servers).
# Opt-in so the CI's linux job does not depend on nlohmann-json3-dev.
option(CHRONOUI_CLAUDEMM_LINUX "Build the Linux ClaudeMM (needs nlohmann-json3-dev)" OFF)
if(NOT WIN32 AND CHRONOUI_CLAUDEMM_LINUX AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/ClaudeMM/CMakeLists.txt")
    add_subdirectory(ClaudeMM)
endif()
