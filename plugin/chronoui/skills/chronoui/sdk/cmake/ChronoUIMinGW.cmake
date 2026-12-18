# GCC or clang on Windows (MinGW-w64): the things MSVC gets without asking.
# The Windows SDK targets the newest Windows, `#pragma comment(lib)` in the
# headers names the libraries, and the linker takes the manifest and the wide
# entry point as flags; with MinGW-w64 each of them has to be said. Included by
# the root CMakeLists.txt and by the installed ChronoUIConfig.cmake, `if(MINGW)`.

# chronoui_mingw_headers(<target> [BUILD_ONLY]): for whatever includes the headers.
#   BUILD_ONLY  for this tree's own chronoui_virtual, which is also EXPORTED: the
#               settings stay out of the installed package (else a package installed
#               from a GCC configure hands -Wno-* to MSVC projects). The package adds
#               them at the consumer instead, by the consumer's compiler.
function(chronoui_mingw_headers target)
    cmake_parse_arguments(PARSE_ARGV 1 _arg "BUILD_ONLY" "" "")
    # MinGW-w64 defaults to Windows 7 and hides the per-monitor DPI API (GetDpiForWindow).
    set(_defs _WIN32_WINNT=0x0A00 WINVER=0x0A00)
    set(_libs d2d1 dwrite windowscodecs ole32 shell32)
    # The same two as on Linux: the pragmas above, and the one-line `if (x) a; b;` style.
    set(_opts -Wno-unknown-pragmas -Wno-misleading-indentation)
    if(_arg_BUILD_ONLY)
        foreach(_list _defs _libs _opts)
            list(TRANSFORM ${_list} PREPEND "$<BUILD_INTERFACE:")
            list(TRANSFORM ${_list} APPEND ">")
        endforeach()
    endif()
    target_compile_definitions(${target} INTERFACE ${_defs})
    target_link_libraries(${target} INTERFACE ${_libs})
    target_compile_options(${target} INTERFACE ${_opts})
endfunction()

# chronoui_mingw_app(<target>): for a window app (entry point wWinMain).
#   -municode   wWinMain instead of WinMain
#   -static     libstdc++ / libgcc / winpthread inside the exe, no DLLs beside it
#   manifest    Common-Controls v6 (chronoui_app.manifest). GCC already links a
#               manifest of its own into every exe (default-manifest.o, looked up
#               on its startfile path) and ld keeps both when it gets a second one
#               (".rsrc merge failure: multiple non-default manifests", exit 0, two
#               resources with id 1). So ours is compiled under that name in the
#               build tree and -B makes GCC find it first: one manifest, ours.
#               clang has no default manifest: there the .rc is a plain source.
function(chronoui_mingw_app target)
    target_link_options(${target} PRIVATE -municode -static)
    if(NOT CMAKE_CXX_COMPILER_ID STREQUAL "GNU")
        target_sources(${target} PRIVATE "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/chronoui_app.rc")
        return()
    endif()
    set(_dir "${CMAKE_BINARY_DIR}/chronoui_manifest")
    if(NOT TARGET chronoui_manifest)
        add_custom_command(OUTPUT "${_dir}/default-manifest.o"
            COMMAND ${CMAKE_COMMAND} -E make_directory "${_dir}"
            COMMAND ${CMAKE_RC_COMPILER} -O coff -i chronoui_app.rc -o "${_dir}/default-manifest.o"
            WORKING_DIRECTORY "${CMAKE_CURRENT_FUNCTION_LIST_DIR}"
            DEPENDS "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/chronoui_app.rc"
                    "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/chronoui_app.manifest"
            VERBATIM)
        add_custom_target(chronoui_manifest DEPENDS "${_dir}/default-manifest.o")
    endif()
    add_dependencies(${target} chronoui_manifest)
    set_property(TARGET ${target} APPEND PROPERTY LINK_DEPENDS "${_dir}/default-manifest.o")
    target_link_options(${target} PRIVATE "-B${_dir}/")
endfunction()
