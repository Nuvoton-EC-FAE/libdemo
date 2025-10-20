#!/bin/bash
# Copyright (c) 2025 Your Organization
# SPDX-License-Identifier: Apache-2.0
#
# Build libdemo static library with configurable build type
# Usage: ./build.sh [debug|release]
#   debug   - Build with debug symbols (-g3 -O0), no stripping
#   release - Build optimized (-O2), strip debug symbols (default)

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ============================================================================
# Load Configuration
# Priority: 1. build.config file, 2. Environment variables, 3. Auto-detect
# ============================================================================

# Try to load configuration from build.config file
CONFIG_FILE="${SCRIPT_DIR}/build.config"
if [ -f "${CONFIG_FILE}" ]; then
	echo "Loading configuration from build.config..."
	source "${CONFIG_FILE}"
fi

# Auto-detect Zephyr SDK if not configured
if [ -z "${ZEPHYR_SDK_PATH}" ]; then
	# Common Zephyr SDK installation paths
	COMMON_PATHS=(
		"${HOME}/zephyr-sdk-0.17.0"
		"/opt/zephyr-sdk-0.17.0"
		"/usr/local/zephyr-sdk-0.17.0"
		"${HOME}/.local/zephyr-sdk-0.17.0"
	)

	for path in "${COMMON_PATHS[@]}"; do
		if [ -d "${path}" ]; then
			ZEPHYR_SDK_PATH="${path}"
			echo "Auto-detected Zephyr SDK at: ${ZEPHYR_SDK_PATH}"
			break
		fi
	done
fi

# Set default values if still not configured
: "${ZEPHYR_SDK_PATH:=}"
: "${TOOLCHAIN_PREFIX:=arm-zephyr-eabi}"
: "${ARM_CPU:=cortex-m4}"
: "${ARM_THUMB:=-mthumb}"
: "${ARM_ABI:=-mabi=aapcs}"
: "${ARM_FP16:=-mfp16-format=ieee}"
: "${ARM_TP:=-mtp=soft}"

# Validate that SDK path is set
if [ -z "${ZEPHYR_SDK_PATH}" ]; then
	echo "========================================" >&2
	echo "ERROR: Zephyr SDK path not configured!" >&2
	echo "========================================" >&2
	echo "" >&2
	echo "Please configure your environment in one of these ways:" >&2
	echo "" >&2
	echo "Option 1 (Recommended): Create build.config file" >&2
	echo "  cp build.config.example build.config" >&2
	echo "  # Edit build.config with your SDK path" >&2
	echo "  ./build.sh" >&2
	echo "" >&2
	echo "Option 2: Set environment variable" >&2
	echo "  export ZEPHYR_SDK_PATH=/path/to/zephyr-sdk" >&2
	echo "  ./build.sh" >&2
	echo "" >&2
	echo "Common SDK locations:" >&2
	echo "  - \${HOME}/zephyr-sdk-0.17.0" >&2
	echo "  - /opt/zephyr-sdk-0.17.0" >&2
	echo "" >&2
	exit 1
fi

# ============================================================================
# End of Configuration Loading
# ============================================================================

# Parse build type argument
BUILD_TYPE="${1:-release}"

if [[ "$BUILD_TYPE" != "debug" && "$BUILD_TYPE" != "release" ]]; then
	echo "Error: Invalid build type '$BUILD_TYPE'"
	echo "Usage: $0 [debug|release]"
	echo "  debug   - Build with debug symbols, can step into source in GDB"
	echo "  release - Build optimized without debug symbols (default)"
	exit 1
fi

BUILD_DIR="${SCRIPT_DIR}/build_${BUILD_TYPE}"
LIB_DIR="${SCRIPT_DIR}/lib"

# Construct toolchain paths
ARM_TOOLCHAIN="${ZEPHYR_SDK_PATH}/${TOOLCHAIN_PREFIX}/bin"
ARM_GCC="${ARM_TOOLCHAIN}/${TOOLCHAIN_PREFIX}-gcc"
ARM_AR="${ARM_TOOLCHAIN}/${TOOLCHAIN_PREFIX}-ar"
ARM_RANLIB="${ARM_TOOLCHAIN}/${TOOLCHAIN_PREFIX}-ranlib"
ARM_STRIP="${ARM_TOOLCHAIN}/${TOOLCHAIN_PREFIX}-strip"

# Check if toolchain exists
if [ ! -f "${ARM_GCC}" ]; then
	echo "========================================" >&2
	echo "ERROR: ARM toolchain not found!" >&2
	echo "========================================" >&2
	echo "" >&2
	echo "Expected GCC: ${ARM_GCC}" >&2
	echo "" >&2
	echo "Current configuration:" >&2
	echo "  ZEPHYR_SDK_PATH=${ZEPHYR_SDK_PATH}" >&2
	echo "  TOOLCHAIN_PREFIX=${TOOLCHAIN_PREFIX}" >&2
	echo "" >&2
	echo "Please verify:" >&2
	echo "  1. Zephyr SDK is installed at the specified path" >&2
	echo "  2. Toolchain prefix is correct for your SDK version" >&2
	echo "" >&2
	echo "To fix, edit your build.config file:" >&2
	echo "  ${CONFIG_FILE}" >&2
	echo "" >&2
	exit 1
fi

echo "==================================="
echo "Building libdemo static library"
echo "Build type: ${BUILD_TYPE}"
echo "==================================="
echo "Configuration:"
if [ -f "${CONFIG_FILE}" ]; then
	echo "  Config file: build.config"
else
	echo "  Config file: (not found, using defaults)"
fi
echo "  SDK Path: ${ZEPHYR_SDK_PATH}"
echo "  Toolchain: ${TOOLCHAIN_PREFIX}"
echo "  Target CPU: ${ARM_CPU}"
echo "==================================="

# Clean and create build directory
echo "Cleaning previous build artifacts..."
rm -rf "${BUILD_DIR}"
mkdir -p "${BUILD_DIR}"
mkdir -p "${LIB_DIR}"
echo "✓ Cleaned build_${BUILD_TYPE} directory"

# Construct ARM compiler flags from configuration
ARM_FLAGS="-mcpu=${ARM_CPU} ${ARM_THUMB} ${ARM_ABI} ${ARM_FP16} ${ARM_TP}"

# Configure build flags based on build type
if [ "$BUILD_TYPE" = "debug" ]; then
	CMAKE_BUILD_TYPE="Debug"
	CMAKE_BUILD_TYPE_UPPER="DEBUG"
	C_FLAGS_EXTRA="-g3 -O0"
	OUTPUT_FILE="libdemo_debug.a"
	STRIP_DEBUG=false
else
	CMAKE_BUILD_TYPE="Release"
	CMAKE_BUILD_TYPE_UPPER="RELEASE"
	C_FLAGS_EXTRA="-O2 -DNDEBUG"
	OUTPUT_FILE="libdemo.a"
	STRIP_DEBUG=true
fi

# Run CMake build
cd "${BUILD_DIR}"
cmake .. \
	-DCMAKE_SYSTEM_NAME=Generic \
	-DCMAKE_SYSTEM_PROCESSOR=arm \
	-DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
	-DCMAKE_C_COMPILER="${ARM_GCC}" \
	-DCMAKE_AR="${ARM_AR}" \
	-DCMAKE_RANLIB="${ARM_RANLIB}" \
	-DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE} \
	-DCMAKE_C_FLAGS_${CMAKE_BUILD_TYPE_UPPER}="${C_FLAGS_EXTRA} ${ARM_FLAGS}" \
	-DCMAKE_C_FLAGS="${ARM_FLAGS}"

cmake --build .

# Strip debug symbols for release build only
if [ "$STRIP_DEBUG" = true ]; then
	if [ -f "${ARM_STRIP}" ]; then
		"${ARM_STRIP}" --strip-debug libdemo.a
		echo "Stripped debug symbols using ${TOOLCHAIN_PREFIX}-strip"
	else
		echo "Warning: strip tool not found at ${ARM_STRIP}, skipping strip operation"
	fi
fi

# Copy generated static library
cp libdemo.a "${LIB_DIR}/${OUTPUT_FILE}"

# Copy to Zephyr app if path is configured
if [ -n "${ZEPHYR_APP_LIB_PATH}" ]; then
	# Convert relative path to absolute if needed
	if [[ "${ZEPHYR_APP_LIB_PATH}" != /* ]]; then
		APP_LIB_PATH_ABS="${SCRIPT_DIR}/${ZEPHYR_APP_LIB_PATH}"
	else
		APP_LIB_PATH_ABS="${ZEPHYR_APP_LIB_PATH}"
	fi

	# Get the app root directory (parent of lib directory)
	APP_ROOT_DIR="$(dirname "${APP_LIB_PATH_ABS}")"

	# Create app lib directory if it doesn't exist
	mkdir -p "${APP_LIB_PATH_ABS}"

	# Copy library to app
	cp "${LIB_DIR}/${OUTPUT_FILE}" "${APP_LIB_PATH_ABS}/"
	echo "✓ Copied library to app: ${APP_LIB_PATH_ABS}/${OUTPUT_FILE}"

	# Copy include files to app
	if [ -d "${SCRIPT_DIR}/include" ]; then
		mkdir -p "${APP_ROOT_DIR}/include"
		cp -r "${SCRIPT_DIR}/include/"* "${APP_ROOT_DIR}/include/"
		echo "✓ Copied header files to app: ${APP_ROOT_DIR}/include/"
	fi
fi

echo ""
echo "==================================="
echo "✓ Library built successfully!"
echo "Output: ${LIB_DIR}/${OUTPUT_FILE}"
if [ -f "${LIB_DIR}/${OUTPUT_FILE}" ]; then
	echo "Library size: $(du -h ${LIB_DIR}/${OUTPUT_FILE} | cut -f1)"
fi
echo "==================================="
echo ""

if [ "$BUILD_TYPE" = "debug" ]; then
	echo "Debug build completed:"
	echo "  - Debug symbols: INCLUDED (-g3)"
	echo "  - Optimization: DISABLED (-O0)"
	echo "  - GDB can step into source code"
	echo ""
	echo "To use in your app:"
	echo "  target_link_libraries(app PRIVATE \${CMAKE_CURRENT_SOURCE_DIR}/lib/${OUTPUT_FILE})"
else
	echo "Release build completed:"
	echo "  - Debug symbols: STRIPPED"
	echo "  - Optimization: ENABLED (-O2)"
	echo "  - Smaller size, faster execution"
	echo ""
	echo "To use in your app:"
	echo "  target_link_libraries(app PRIVATE \${CMAKE_CURRENT_SOURCE_DIR}/lib/${OUTPUT_FILE})"
fi
echo ""
