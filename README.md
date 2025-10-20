# libdemo - Prebuilt Static Library for Zephyr

A simple math operations library that can be built as a prebuilt static library for use in Zephyr applications.

## Quick Start

### 1. First Time Setup

```bash
# Clone and create your configuration
cp build.config.example build.config
vim build.config  # Edit with your SDK path

# Build the library
./build.sh release    # Linux/WSL/macOS
.\build.ps1 release   # Windows PowerShell
```

### 2. Build Commands

```bash
# Linux/WSL/macOS
./build.sh debug      # Debug version (with symbols)
./build.sh release    # Release version (optimized, default)

# Windows PowerShell
.\build.ps1 debug     # Debug version (with symbols)
.\build.ps1 release   # Release version (optimized, default)
```

### 3. Use in Your Zephyr App

The library and headers are automatically copied to your app after build (configurable in `build.config`).

**CMakeLists.txt:**
```cmake
# Add include path
target_include_directories(app PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/include)

# Link the library
target_link_libraries(app PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/lib/libdemo.a)

# For debug version (can step into source):
# target_link_libraries(app PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/lib/libdemo_debug.a)
```

**Your code:**
```c
#include <libdemo/math_ops.h>

int result = libdemo_add(5, 3);
```

## Directory Structure

```
libdemo/
├── build.sh              # Build script (Linux/WSL/macOS)
├── build.ps1             # Build script (Windows PowerShell)
├── build.config          # Your personal configuration (not in git)
├── build.config.example  # Configuration template
├── CMakeLists.txt        # Standalone build configuration
├── README.md             # This file
├── .gitattributes        # Line ending configuration
├── .gitignore            # Git ignore rules
├── include/
│   └── libdemo/
│       └── math_ops.h    # Public API header
├── src/
│   └── math_ops.c        # Implementation
└── lib/
    ├── libdemo.a          # Release build (optimized, stripped)
    └── libdemo_debug.a    # Debug build (with symbols)
```

## Configuration

### Option 1: Configuration File (Recommended)

Create `build.config` from the template:

```bash
cp build.config.example build.config
```

Edit `build.config`:

```bash
# Path to your Zephyr SDK installation
# Use forward slashes (/) for cross-platform compatibility
ZEPHYR_SDK_PATH=/home/cyliu/zephyr-sdk-0.17.0

# Auto-copy to Zephyr app (optional)
# Relative or absolute path to your app's lib directory
ZEPHYR_APP_LIB_PATH=../../../ecfw_demo/app/demo_libdemo/lib
```

**Important:**
- `build.config` is personal and NOT committed to git
- Use forward slashes `/` for paths (works on all platforms)
- On Windows: `C:/Users/name/path` NOT `C:\\Users\\name\\path`

## Build Requirements

### Linux/WSL/macOS

- Zephyr SDK 0.17.0 or compatible
- CMake 3.20+
- make or ninja
- bash

Everything should work out of the box if SDK is installed.

### Windows (PowerShell)

**Prerequisites:**

1. **Zephyr SDK** - Cross-compilation toolchain
   - Download from: https://github.com/zephyrproject-rtos/sdk-ng/releases
   - Install to: `C:\zephyr-sdk-0.17.0` (recommended)

2. **CMake** - Build system generator
   - Download from: https://cmake.org/download/
   - Add to PATH during installation

3. **Make** - Build tool (choose one):

   **Option A: Use Chocolatey (Recommended)**
   ```powershell
   # Install Chocolatey (if not installed)
   Set-ExecutionPolicy Bypass -Scope Process -Force
   [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072
   iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))

   # Install make
   choco install make

   # Restart PowerShell and build
   .\build.ps1 debug
   ```


## Build Outputs

| Build Type | Output File | Size | Flags | Debug Symbols |
|------------|-------------|------|-------|---------------|
| Debug | `lib/libdemo_debug.a` | ~44KB | `-g3 -O0` | Included |
| Release | `lib/libdemo.a` | ~1.4KB | `-O2` | Stripped |

**Debug Build:**
- Full debug symbols (`-g3`)
- No optimization (`-O0`)
- Can step into source code with GDB
- Larger file size

**Release Build:**
- Optimized code (`-O2`)
- Debug symbols stripped
- Smaller size, faster execution
- Cannot step into source
