# Engineering Handoff: Packaging and Runtime Data

## Purpose

This records the next packaging/runtime work items and the order in
which they should be tackled. It is a handoff, not an implementation.

## Current State

- Windows workflows build one artifact per architecture and name them
  `U4DEU-Win32-*`, `U4DEU-Win64-*`, and `U4DEU-WinARM64-*`.
- The macOS artifact is named `U4DEU-macos-*`.
- The stale install rules were removed from `src/Makefile.windows`.
  `ICON_FILE` is now inlined as `/usr/local/share/pixmaps/u4.bmp`.
- MINGW package pins in `windows-stuff/msys2.sh` and the Windows
  workflows are current, including `libogg-1.3.6-1`.
- `src/gamedata.cpp` already has `downloadGameData()` and
  `decodeDocumentation()`, and `src/u4.cpp` calls both.
- `apple-stuff/build-app.sh` ships `*.pdf.xor` files and expects them
  to be decoded on first start.
- The Windows archive still relies on `u4.bat`, `u4-64.bat`, and
  `u4-ARM64.bat` for game data download and PDF decoding.
- `src/win32/xu4.iss` is a stale Inno Setup script and has not been
  converted to the current payload.

## Work Order

1. macOS documentation decoding.
2. Windows data download and PDF decoding without batch files.
3. Inno Setup installer.

The first two items share the runtime data/documentation path. The
installer must package the final no-batch Windows payload, so it is
last.

## 1. macOS Documentation Decoding

Goal: the macOS bundle decodes shipped `*.pdf.xor` files into usable
PDFs on the target system.

Known starting points:

- `src/gamedata.cpp`: `decodeDocumentation()`.
- `src/u4.cpp`: calls `decodeDocumentation()` after game data lookup.
- `apple-stuff/build-app.sh`: copies `*.pdf.xor` and `LIESMICH.TXT`
  into the bundle and notes that decoding happens on first start.

Work to do:

- Verify the call actually runs for a released bundle.
- Confirm the decoded files land somewhere the user can find them and
  that the signed bundle is not modified at runtime.
- Keep failures non-fatal for game startup unless that is already the
  established behavior.
- Do not change the macOS artifact name; it is already aligned.

## 2. Windows Data and PDF Handling Without Batch Files

Goal: a Windows release works without `u4.bat`, `u4-64.bat`, or
`u4-ARM64.bat`.

Known starting points:

- `src/gamedata.cpp`: `downloadGameData()` and
  `decodeDocumentation()`.
- `src/u4.cpp`: already gates download on missing `AVATAR.EXE`.
- `windows-stuff/msys2.sh`: caches/stages `ultima4.zip`.
- The three Windows workflows stage `ultima4.zip`, `*.pdf.xor`,
  documentation, and the platform executable/DLL set.

Work to do:

- Make the Windows executable perform the same automatic download and
  verification that the bundle path already uses.
- Make the Windows executable decode `*.pdf.xor` using the game data
  key, without calling `xorbin.exe` from a batch file.
- Keep the current single-artifact staging layout.
- Remove batch-only responsibility only after parity is demonstrated.
- Keep the `.lnk` line as-is except for required directory/name edits;
  it is already the original line with the minimal substitutions.

## 3. Inno Setup Installer

Goal: one 32-bit installer that bundles all three Windows builds and
installs the right executable for the target system.

Known starting point:

- `src/win32/xu4.iss` is old and should be used as a base only.

Work to do:

- Update metadata, publisher/URL fields, output name, and source paths.
- Include the final shared payload from item 2.
- Bundle the Win32, Win64, and ARM64 executables.
- Decide the install-time architecture check and make it select only
  one executable/DLL set.
- Build the installer in the Windows release workflow after artifact
  staging, then upload it as the Windows installer artifact/asset.
- Do not do this before item 2; otherwise the installer will encode a
  layout that is about to change.

## Verification Notes

- Run `git diff --check` after each item.
- Keep edits ASCII, LF, no tabs outside Makefiles, and lines <=79
  chars.
- For MINGW64 local builds use
  `cmd //c 'windows-stuff\msys2.cmd build 64'`.
- Shortcut behavior should be checked in GitHub or by the user; avoid
  ad hoc local `.lnk` launch tests.
- Keep `AGENTS.md` in sync when a build/CI fact becomes durable.
