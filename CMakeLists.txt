# Copyright (c) 2025 Your Organization
# SPDX-License-Identifier: Apache-2.0
#
# Standalone build script for generating static library
# This is used by build_lib.sh to create prebuilt libdemo.a (without debug symbols)

cmake_minimum_required(VERSION 3.20.0)
project(libdemo C)

# Compilation options
set(CMAKE_C_STANDARD 99)

# Allow build type to be set from command line (default: Release)
if(NOT CMAKE_BUILD_TYPE)
	set(CMAKE_BUILD_TYPE Release)
endif()

# Common compiler flags
set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -Wall -Wextra -ffunction-sections -fdata-sections")

# Debug mode: with debug symbols, no optimization
set(CMAKE_C_FLAGS_DEBUG "-g3 -O0")

# Release mode: optimized, no debug info
set(CMAKE_C_FLAGS_RELEASE "-O2 -DNDEBUG -g0")

# Create static library
# Note: CMake adds 'lib' prefix automatically, so 'demo' -> 'libdemo.a'
add_library(demo STATIC
	src/math_ops.c
)

# Set include path
target_include_directories(demo PUBLIC
	${CMAKE_CURRENT_SOURCE_DIR}/include
)

# Output information
message(STATUS "Building libdemo as standalone static library (${CMAKE_BUILD_TYPE} mode)")
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
	message(STATUS "Debug symbols: ENABLED (-g3)")
	message(STATUS "Optimization: DISABLED (-O0)")
else()
	message(STATUS "Debug symbols: DISABLED (-g0)")
	message(STATUS "Optimization: ENABLED (-O2)")
endif()
message(STATUS "Output: ${CMAKE_BINARY_DIR}/libdemo.a")
