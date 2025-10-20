# Copyright (c) 2025 Your Organization
# SPDX-License-Identifier: Apache-2.0
#
# Build libdemo static library with configurable build type (PowerShell version)
# Usage: .\build.ps1 [debug|release]
#   debug   - Build with debug symbols (-g3 -O0), no stripping
#   release - Build optimized (-O2), strip debug symbols (default)

param(
    [Parameter(Position=0)]
    [ValidateSet("debug", "release")]
    [string]$BuildType = "release"
)

# Stop on errors
$ErrorActionPreference = "Stop"

# Get script directory
$ScriptDir = $PSScriptRoot

# ============================================================================
# Load Configuration
# Priority: 1. build.config file, 2. Environment variables, 3. Auto-detect
# ============================================================================

# Try to load configuration from build.config file
$ConfigFile = Join-Path $ScriptDir "build.config"
if (Test-Path $ConfigFile) {
    Write-Host "Loading configuration from build.config..." -ForegroundColor Cyan

    # Parse config file (simple key=value format)
    Get-Content $ConfigFile | ForEach-Object {
        $line = $_.Trim()
        # Skip comments and empty lines
        if ($line -and -not $line.StartsWith("#")) {
            if ($line -match '^([^=]+)=(.*)$') {
                $key = $matches[1].Trim()
                $value = $matches[2].Trim()
                Set-Item -Path "env:$key" -Value $value
            }
        }
    }
}

# Auto-detect Zephyr SDK if not configured
if (-not $env:ZEPHYR_SDK_PATH) {
    # Common Zephyr SDK installation paths
    $CommonPaths = @(
        "$env:USERPROFILE\zephyr-sdk-0.17.0",
        "C:\zephyr-sdk-0.17.0",
        "/home/$env:USER/zephyr-sdk-0.17.0",  # WSL
        "/opt/zephyr-sdk-0.17.0"              # WSL/Linux
    )

    foreach ($path in $CommonPaths) {
        if (Test-Path $path) {
            $env:ZEPHYR_SDK_PATH = $path
            Write-Host "Auto-detected Zephyr SDK at: $($env:ZEPHYR_SDK_PATH)" -ForegroundColor Green
            break
        }
    }
}

# Set default values if still not configured
if (-not $env:TOOLCHAIN_PREFIX) { $env:TOOLCHAIN_PREFIX = "arm-zephyr-eabi" }
if (-not $env:ARM_CPU) { $env:ARM_CPU = "cortex-m4" }
if (-not $env:ARM_THUMB) { $env:ARM_THUMB = "-mthumb" }
if (-not $env:ARM_ABI) { $env:ARM_ABI = "-mabi=aapcs" }
if (-not $env:ARM_FP16) { $env:ARM_FP16 = "-mfp16-format=ieee" }
if (-not $env:ARM_TP) { $env:ARM_TP = "-mtp=soft" }

# Validate that SDK path is set
if (-not $env:ZEPHYR_SDK_PATH) {
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "ERROR: Zephyr SDK path not configured!" -ForegroundColor Red
    Write-Host "========================================" -ForegroundColor Red
    Write-Host ""
    Write-Host "Please configure your environment in one of these ways:"
    Write-Host ""
    Write-Host "Option 1 (Recommended): Create build.config file" -ForegroundColor Yellow
    Write-Host "  Copy-Item build.config.example build.config"
    Write-Host "  # Edit build.config with your SDK path"
    Write-Host "  .\build.ps1"
    Write-Host ""
    Write-Host "Option 2: Set environment variable" -ForegroundColor Yellow
    Write-Host '  $env:ZEPHYR_SDK_PATH = "C:\path\to\zephyr-sdk"'
    Write-Host "  .\build.ps1"
    Write-Host ""
    Write-Host "Common SDK locations:"
    Write-Host "  - C:\zephyr-sdk-0.17.0 (Windows)"
    Write-Host "  - $env:USERPROFILE\zephyr-sdk-0.17.0 (Windows)"
    Write-Host "  - /home/username/zephyr-sdk-0.17.0 (WSL)"
    Write-Host ""
    exit 1
}

# ============================================================================
# End of Configuration Loading
# ============================================================================

# ============================================================================
# Path Normalization (Important for Windows)
# ============================================================================

# Normalize SDK path: replace backslashes with forward slashes for CMake
# CMake on Windows accepts forward slashes and this avoids escape issues
$env:ZEPHYR_SDK_PATH = $env:ZEPHYR_SDK_PATH -replace '\\\\', '/' -replace '\\', '/'

# Remove trailing slash if present
$env:ZEPHYR_SDK_PATH = $env:ZEPHYR_SDK_PATH.TrimEnd('/')

Write-Host "Normalized SDK Path: $($env:ZEPHYR_SDK_PATH)" -ForegroundColor Cyan

$BuildDir = Join-Path $ScriptDir "build_$BuildType"
$LibDir = Join-Path $ScriptDir "lib"

# Construct toolchain paths using forward slashes (CMake compatible)
$ArmToolchain = "$($env:ZEPHYR_SDK_PATH)/$($env:TOOLCHAIN_PREFIX)/bin"
$ArmGcc = "$ArmToolchain/$($env:TOOLCHAIN_PREFIX)-gcc"
$ArmAr = "$ArmToolchain/$($env:TOOLCHAIN_PREFIX)-ar"
$ArmRanlib = "$ArmToolchain/$($env:TOOLCHAIN_PREFIX)-ranlib"
$ArmStrip = "$ArmToolchain/$($env:TOOLCHAIN_PREFIX)-strip"

# For Windows native paths, add .exe extension
if ($IsWindows -and -not $ArmGcc.EndsWith(".exe")) {
    $ArmGcc += ".exe"
    $ArmAr += ".exe"
    $ArmRanlib += ".exe"
    $ArmStrip += ".exe"
}

# Convert paths to native format for file existence check
$ArmGccNative = $ArmGcc -replace '/', '\'

# Check if toolchain exists (use native path for Test-Path)
if (-not (Test-Path $ArmGccNative)) {
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "ERROR: ARM toolchain not found!" -ForegroundColor Red
    Write-Host "========================================" -ForegroundColor Red
    Write-Host ""
    Write-Host "Expected GCC: $ArmGcc"
    Write-Host ""
    Write-Host "Current configuration:"
    Write-Host "  ZEPHYR_SDK_PATH=$($env:ZEPHYR_SDK_PATH)"
    Write-Host "  TOOLCHAIN_PREFIX=$($env:TOOLCHAIN_PREFIX)"
    Write-Host ""
    Write-Host "Please verify:"
    Write-Host "  1. Zephyr SDK is installed at the specified path"
    Write-Host "  2. Toolchain prefix is correct for your SDK version"
    Write-Host ""
    Write-Host "To fix, edit your build.config file:" -ForegroundColor Yellow
    Write-Host "  $ConfigFile"
    Write-Host ""
    exit 1
}

Write-Host "===================================" -ForegroundColor Cyan
Write-Host "Building libdemo static library" -ForegroundColor Cyan
Write-Host "Build type: $BuildType" -ForegroundColor Cyan
Write-Host "===================================" -ForegroundColor Cyan
Write-Host "Configuration:"
if (Test-Path $ConfigFile) {
    Write-Host "  Config file: build.config"
} else {
    Write-Host "  Config file: (not found, using defaults)"
}
Write-Host "  SDK Path: $($env:ZEPHYR_SDK_PATH)"
Write-Host "  Toolchain: $($env:TOOLCHAIN_PREFIX)"
Write-Host "  Target CPU: $($env:ARM_CPU)"
Write-Host "===================================" -ForegroundColor Cyan

# Clean and create build directory
Write-Host "Cleaning previous build artifacts..." -ForegroundColor Cyan
if (Test-Path $BuildDir) {
    Remove-Item -Recurse -Force $BuildDir
}
New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
New-Item -ItemType Directory -Force -Path $LibDir | Out-Null
Write-Host "✓ Cleaned build_$BuildType directory" -ForegroundColor Green

# Detect available build tool for CMake
Write-Host "Detecting build tools..." -ForegroundColor Cyan
$CMakeGenerator = $null
$MakeTool = $null

# Check for make (from Zephyr SDK or MinGW)
$MakeCommands = @("make", "mingw32-make", "$($env:ZEPHYR_SDK_PATH)\usr\bin\make.exe")
foreach ($cmd in $MakeCommands) {
    try {
        $result = & $cmd --version 2>&1
        if ($LASTEXITCODE -eq 0 -or $result -match "GNU Make") {
            $MakeTool = $cmd
            $CMakeGenerator = "Unix Makefiles"
            Write-Host "  Found make: $cmd" -ForegroundColor Green
            break
        }
    } catch {
        # Continue checking other commands
    }
}

# Check for ninja as fallback
if (-not $MakeTool) {
    try {
        $result = & ninja --version 2>&1
        if ($LASTEXITCODE -eq 0) {
            $MakeTool = "ninja"
            $CMakeGenerator = "Ninja"
            Write-Host "  Found ninja" -ForegroundColor Green
        }
    } catch {
        # Ninja not available
    }
}

# If no build tool found, show error
if (-not $MakeTool) {
    Write-Host "========================================" -ForegroundColor Red
    Write-Host "ERROR: No build tool found!" -ForegroundColor Red
    Write-Host "========================================" -ForegroundColor Red
    Write-Host ""
    Write-Host "CMake needs a build tool (make or ninja) to compile the library."
    Write-Host ""
    Write-Host "Solutions:" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Option 1: Use WSL (Recommended for cross-compilation)" -ForegroundColor Cyan
    Write-Host "  Open WSL terminal and run:"
    Write-Host "  cd /mnt/c/Users/cyliu/Desktop/zephyr/QCOM_37/modules/lib/libdemo"
    Write-Host "  ./build.sh debug"
    Write-Host ""
    Write-Host "Option 2: Install MinGW-w64" -ForegroundColor Cyan
    Write-Host "  1. Download from: https://www.mingw-w64.org/"
    Write-Host "  2. Install and add to PATH"
    Write-Host "  3. Run this script again"
    Write-Host ""
    Write-Host "Option 3: Install Ninja build tool" -ForegroundColor Cyan
    Write-Host "  1. Download from: https://github.com/ninja-build/ninja/releases"
    Write-Host "  2. Add to PATH"
    Write-Host "  3. Run this script again"
    Write-Host ""
    exit 1
}

# Construct ARM compiler flags from configuration
$ArmFlags = "-mcpu=$($env:ARM_CPU) $($env:ARM_THUMB) $($env:ARM_ABI) $($env:ARM_FP16) $($env:ARM_TP)"

# Configure build flags based on build type
if ($BuildType -eq "debug") {
    $CmakeBuildType = "Debug"
    $CFlagsExtra = "-g3 -O0"
    $OutputFile = "libdemo_debug.a"
    $StripDebug = $false
} else {
    $CmakeBuildType = "Release"
    $CFlagsExtra = "-O2 -DNDEBUG"
    $OutputFile = "libdemo.a"
    $StripDebug = $true
}

# Run CMake configure
Push-Location $BuildDir
try {
    Write-Host "Configuring CMake with $CMakeGenerator..." -ForegroundColor Green

    & cmake .. `
        -G "$CMakeGenerator" `
        -DCMAKE_MAKE_PROGRAM="$MakeTool" `
        -DCMAKE_SYSTEM_NAME=Generic `
        -DCMAKE_SYSTEM_PROCESSOR=arm `
        -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY `
        -DCMAKE_C_COMPILER="$ArmGcc" `
        -DCMAKE_AR="$ArmAr" `
        -DCMAKE_RANLIB="$ArmRanlib" `
        "-DCMAKE_BUILD_TYPE=$CmakeBuildType" `
        "-DCMAKE_C_FLAGS_$($CmakeBuildType.ToUpper())=$CFlagsExtra $ArmFlags" `
        "-DCMAKE_C_FLAGS=$ArmFlags"

    if ($LASTEXITCODE -ne 0) {
        throw "CMake configuration failed"
    }

    Write-Host "Building..." -ForegroundColor Green
    & cmake --build .

    if ($LASTEXITCODE -ne 0) {
        throw "CMake build failed"
    }

    # Strip debug symbols for release build only
    if ($StripDebug) {
        if (Test-Path $ArmStrip) {
            Write-Host "Stripping debug symbols..." -ForegroundColor Green
            & "$ArmStrip" --strip-debug libdemo.a
            Write-Host "Stripped debug symbols using $($env:TOOLCHAIN_PREFIX)-strip"
        } else {
            Write-Host "Warning: strip tool not found at $ArmStrip, skipping strip operation" -ForegroundColor Yellow
        }
    }

    # Copy generated static library
    Copy-Item libdemo.a "$LibDir\$OutputFile" -Force

    # Copy to Zephyr app if path is configured
    if ($env:ZEPHYR_APP_LIB_PATH) {
        # Convert to absolute path if relative
        if ([System.IO.Path]::IsPathRooted($env:ZEPHYR_APP_LIB_PATH)) {
            $AppLibPathAbs = $env:ZEPHYR_APP_LIB_PATH
        } else {
            $AppLibPathAbs = Join-Path $ScriptDir $env:ZEPHYR_APP_LIB_PATH
        }

        # Normalize path (forward slashes to backslashes for Windows)
        $AppLibPathAbs = $AppLibPathAbs -replace '/', '\'

        # Get the app root directory (parent of lib directory)
        $AppRootDir = Split-Path $AppLibPathAbs -Parent

        # Create app lib directory if it doesn't exist
        New-Item -ItemType Directory -Force -Path $AppLibPathAbs | Out-Null

        # Copy library to app
        Copy-Item "$LibDir\$OutputFile" "$AppLibPathAbs\" -Force
        Write-Host "✓ Copied library to app: $AppLibPathAbs\$OutputFile" -ForegroundColor Green

        # Copy include files to app
        $IncludeDir = Join-Path $ScriptDir "include"
        if (Test-Path $IncludeDir) {
            $AppIncludeDir = Join-Path $AppRootDir "include"
            New-Item -ItemType Directory -Force -Path $AppIncludeDir | Out-Null
            Copy-Item "$IncludeDir\*" "$AppIncludeDir\" -Recurse -Force
            Write-Host "✓ Copied header files to app: $AppIncludeDir\" -ForegroundColor Green
        }
    }

    Write-Host ""
    Write-Host "===================================" -ForegroundColor Green
    Write-Host "✓ Library built successfully!" -ForegroundColor Green
    Write-Host "Output: $LibDir\$OutputFile"

    if (Test-Path "$LibDir\$OutputFile") {
        $FileSize = (Get-Item "$LibDir\$OutputFile").Length
        $FileSizeKB = [math]::Round($FileSize / 1KB, 1)
        Write-Host "Library size: $FileSizeKB KB"
    }
    Write-Host "===================================" -ForegroundColor Green
    Write-Host ""

    if ($BuildType -eq "debug") {
        Write-Host "Debug build completed:"
        Write-Host "  - Debug symbols: INCLUDED (-g3)" -ForegroundColor Cyan
        Write-Host "  - Optimization: DISABLED (-O0)" -ForegroundColor Cyan
        Write-Host "  - GDB can step into source code" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "To use in your app:"
        Write-Host '  target_link_libraries(app PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/lib/' + $OutputFile + ')'
    } else {
        Write-Host "Release build completed:"
        Write-Host "  - Debug symbols: STRIPPED" -ForegroundColor Cyan
        Write-Host "  - Optimization: ENABLED (-O2)" -ForegroundColor Cyan
        Write-Host "  - Smaller size, faster execution" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "To use in your app:"
        Write-Host '  target_link_libraries(app PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/lib/' + $OutputFile + ')'
    }
    Write-Host ""

} catch {
    Write-Host "Build failed: $_" -ForegroundColor Red
    exit 1
} finally {
    Pop-Location
}
