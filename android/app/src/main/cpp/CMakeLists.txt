cmake_minimum_required(VERSION 3.18.1)

project(cfx)

option(CFG_O "o" OFF)
option(CFG_OF "of" OFF)
option(CFG_OS "os" ON)
option(CFG_OB "ob" OFF)
option(CFG_OP "op" ON)
set(CFG_VB "" CACHE STRING "Encrypted native vault")
set(CFG_VK "" CACHE STRING "XSalsa20 key")
set(CFG_VN "" CACHE STRING "XSalsa20 nonce")

add_library(cfx SHARED native_collector.cpp)

function(hex_to_xor_array input_hex mask output_values output_size)
    string(REGEX REPLACE "[ \t\r\n]" "" clean_hex "${input_hex}")
    string(LENGTH "${clean_hex}" clean_len)

    if(NOT clean_hex STREQUAL "" AND NOT clean_hex MATCHES "^[0-9a-fA-F]+$")
        message(FATAL_ERROR "bad hex")
    endif()

    math(EXPR remainder "${clean_len} % 2")
    if(NOT remainder EQUAL 0)
        message(FATAL_ERROR "bad len")
    endif()

    if(clean_len EQUAL 0)
        set(${output_values} "0" PARENT_SCOPE)
        set(${output_size} "0" PARENT_SCOPE)
        return()
    endif()

    math(EXPR count "${clean_len} / 2")
    math(EXPR last "${count} - 1")
    set(values "")
    foreach(index RANGE 0 ${last})
        math(EXPR offset "${index} * 2")
        string(SUBSTRING "${clean_hex}" ${offset} 2 byte_hex)
        math(EXPR dynamic_mask "(${mask} + (${index} * 29)) & 255")
        math(EXPR encoded "(0x${byte_hex} ^ ${dynamic_mask}) & 255")
        list(APPEND values "${encoded}")
    endforeach()

    string(REPLACE ";" ", " joined "${values}")
    set(${output_values} "${joined}" PARENT_SCOPE)
    set(${output_size} "${count}" PARENT_SCOPE)
endfunction()

hex_to_xor_array("${CFG_VB}" 91 C0 C1)
hex_to_xor_array("${CFG_VK}" 167 C2 C3)
hex_to_xor_array("${CFG_VN}" 211 C4 C5)

set(CFG_H "${CMAKE_CURRENT_BINARY_DIR}/cfg.h")
file(WRITE "${CFG_H}" "#pragma once\n")
file(APPEND "${CFG_H}" "#include <cstddef>\n")
file(APPEND "${CFG_H}" "static constexpr unsigned char kC0[] = {${C0}};\n")
file(APPEND "${CFG_H}" "static constexpr std::size_t kC1 = ${C1};\n")
file(APPEND "${CFG_H}" "static constexpr unsigned char kC2 = 91;\n")
file(APPEND "${CFG_H}" "static constexpr unsigned char kC3[] = {${C2}};\n")
file(APPEND "${CFG_H}" "static constexpr std::size_t kC4 = ${C3};\n")
file(APPEND "${CFG_H}" "static constexpr unsigned char kC5 = 167;\n")
file(APPEND "${CFG_H}" "static constexpr unsigned char kC6[] = {${C4}};\n")
file(APPEND "${CFG_H}" "static constexpr std::size_t kC7 = ${C5};\n")
file(APPEND "${CFG_H}" "static constexpr unsigned char kC8 = 211;\n")

target_compile_options(cfx PRIVATE
    -fvisibility=hidden
    -fvisibility-inlines-hidden
    $<$<OR:$<CONFIG:Release>,$<CONFIG:RelWithDebInfo>>:-g0>
    $<$<OR:$<CONFIG:Release>,$<CONFIG:RelWithDebInfo>>:-ffunction-sections>
    $<$<OR:$<CONFIG:Release>,$<CONFIG:RelWithDebInfo>>:-fdata-sections>
)

target_link_options(cfx PRIVATE
    $<$<OR:$<CONFIG:Release>,$<CONFIG:RelWithDebInfo>>:-Wl,--gc-sections>
    $<$<OR:$<CONFIG:Release>,$<CONFIG:RelWithDebInfo>>:-Wl,--strip-debug>
    $<$<OR:$<CONFIG:Release>,$<CONFIG:RelWithDebInfo>>:-Wl,--strip-all>
    -Wl,--exclude-libs,ALL
)

target_include_directories(cfx PRIVATE "${CMAKE_CURRENT_BINARY_DIR}")

if(CFG_O)
    target_compile_options(cfx PRIVATE "SHELL:-O1")
    target_compile_options(cfx PRIVATE "SHELL:-mllvm -sobf")
    if(CFG_OF)
        target_compile_options(cfx PRIVATE "SHELL:-mllvm -fla")
    endif()
    if(CFG_OS)
        target_compile_options(cfx PRIVATE "SHELL:-mllvm -sub")
    endif()
    if(CFG_OB)
        target_compile_options(cfx PRIVATE "SHELL:-mllvm -bcf")
    endif()
    if(CFG_OP)
        target_compile_options(cfx PRIVATE "SHELL:-mllvm -split")
    endif()
endif()

set(CFG_EXPORTS "${CMAKE_CURRENT_BINARY_DIR}/cfx.exports.map")
file(WRITE "${CFG_EXPORTS}" "{\n")
file(APPEND "${CFG_EXPORTS}" "  global:\n")
file(APPEND "${CFG_EXPORTS}" "    JNI_OnLoad;\n")
file(APPEND "${CFG_EXPORTS}" "    Java_com_mirrrrros_booker_tree_MainActivity_initializeCollector;\n")
file(APPEND "${CFG_EXPORTS}" "    c0; c1; c2; c3; c4; c5; c6; c7;\n")
file(APPEND "${CFG_EXPORTS}" "  local: *;\n")
file(APPEND "${CFG_EXPORTS}" "};\n")
target_link_options(cfx PRIVATE "-Wl,--version-script=${CFG_EXPORTS}")

find_library(log-lib log)
target_link_libraries(cfx ${log-lib})
