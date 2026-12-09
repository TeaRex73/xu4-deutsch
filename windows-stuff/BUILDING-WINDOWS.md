# Local Windows development builds

These helpers live in `windows-stuff/` and are for quick local testing.
They are not a replacement for the release packages built by the GitHub
Actions workflows.

## Requirements

- Windows with MSYS2 installed. The default `C:\msys64` is detected.
  Set `MSYS2_ROOT` if MSYS2 is installed elsewhere.
- A checkout of this repository.
- Internet access the first time dependencies and `ultima4.zip` are fetched.

## Quick start

Run these commands from `cmd.exe` or PowerShell in the repository root:

    windows-stuff\msys2.cmd run 64

This installs missing MSYS2 packages, builds the 64-bit Intel target,
stages a local test copy, and starts it.

Build without starting the game:

    windows-stuff\msys2.cmd build 64

Only install dependencies:

    windows-stuff\msys2.cmd deps 64

Remove build products for one architecture:

    windows-stuff\msys2.cmd clean 64

Build all three Windows targets:

    windows-stuff\msys2.cmd build all

## Architectures

| Name    | Toolchain             | Notes                         |
| ------- | --------------------- | ----------------------------- |
| `32`    | `MINGW32`             | 32-bit Intel                  |
| `64`    | `MINGW64`             | 64-bit Intel; the default     |
| `arm64` | `CLANGARM64`          | Windows on ARM only           |

The 32-bit build runs on both 32-bit and 64-bit Intel Windows. The 64-bit
build needs 64-bit Intel Windows. The ARM64 build needs ARM64 Windows.

## From an MSYS2 shell

Open the MSYS2 shell for the target architecture, then run from the
repository root:

    bash windows-stuff/msys2.sh build
    bash windows-stuff/msys2.sh run

Alternatively, change into `windows-stuff/` and run `bash msys2.sh ...`.

Use the `MSYS2 MINGW32`, `MSYS2 MINGW64`, or `MSYS2 CLANGARM64` shortcut.
The script checks `MSYSTEM` and refuses to build in the wrong shell.

Cross-architecture commands such as `build all` are handled by
`windows-stuff\msys2.cmd`.

## Results

Test copies are written here:

    build/msys2/32/Daten
    build/msys2/64/Daten
    build/msys2/arm64/Daten

Incremental builds are kept per architecture. When you switch to a
different architecture, the script removes the existing `src/*.o` files
first, because the old objects would otherwise be reused with the wrong
compiler.

`ultima4.zip` is cached in `build/msys2/cache`. The staged copy also
contains the required DLLs, config, graphics, music, sound, talk, and
`xu4.cfg`, so it behaves like a release package for testing.

Local builds keep `DEFAULT_SCALE 1`. With sdl12-compat the window is
scaled by the SDL layer, so the legacy `DEFAULT_SCALE 2` build is not
needed here.

The game saves settings and savegames in `%APPDATA%\xu4`, as usual. The
helper only creates a default `xu4.cfg` there when no settings file exists
yet.

## Environment

Set `JOBS` to override the default build parallelism:

    set JOBS=12
    windows-stuff\msys2.cmd build 64
