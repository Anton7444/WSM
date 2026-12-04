cmake_minimum_required(VERSION 3.25)
project(WSM VERSION 0.1.0 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

if(MSVC)
    add_compile_options(/W4 /utf-8 /EHsc /MP)
    add_compile_definitions(_CRT_SECURE_NO_WARNINGS NOMINMAX WIN32_LEAN_AND_MEAN UNICODE _UNICODE)
endif()

set(WSM_TARGET_ARCH "x64")
if(CMAKE_VS_PLATFORM_NAME MATCHES "^[Aa][Rr][Mm]64$"
   OR CMAKE_GENERATOR_PLATFORM MATCHES "^[Aa][Rr][Mm]64$"
   OR MSVC_CXX_ARCHITECTURE_ID MATCHES "^[Aa][Rr][Mm]64$"
   OR CMAKE_SYSTEM_PROCESSOR MATCHES "^([Aa][Rr][Mm]64|[Aa][Aa][Rr][Cc][Hh]64)$")
    set(WSM_TARGET_ARCH "arm64")
endif()
message(STATUS "WSM target architecture: ${WSM_TARGET_ARCH}")

set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
set(CMAKE_ARCHIVE_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/lib")

add_subdirectory(src/wsm-proto)
add_subdirectory(src/wsm-core)
add_subdirectory(src/wsm-compositor)
add_subdirectory(src/wsm-services)
add_subdirectory(src/wsm-runtime)

enable_testing()
add_subdirectory(tests)
