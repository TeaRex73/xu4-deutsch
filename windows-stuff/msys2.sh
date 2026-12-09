#!/usr/bin/env bash
set -euo pipefail
shopt -s nullglob

die() {
    echo "error: $*" >&2
    exit 1
}

usage() {
    cat <<'EOF'
Usage: bash windows-stuff/msys2.sh <action>

Run this from the matching MSYS2 shell, or use windows-stuff/msys2.cmd on
Windows. That wrapper selects the environment and supports all three
targets.

Actions:
  deps    Install build dependencies for the current MSYS2 environment.
  build   Install missing dependencies, build, and stage a local test copy.
  run     Build if needed, then start the staged game.
  clean   Remove build products and the staged test copy.

The staged copy is written to build/msys2/<arch>/Daten.
Release packages are still built only by the GitHub Actions workflows.
EOF
}

script_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo="$(CDPATH= cd -- "$script_dir/.." && pwd)"
src="$repo/src"

action="${1:-}"
[ -n "$action" ] || {
    usage
    exit 1
}
[ "$#" -eq 1 ] || die "expected exactly one action (try --help)"

case "$action" in
    -h|--help|help)
        usage
        exit 0
        ;;
esac

case "${MSYSTEM:-}" in
    MINGW32)
        arch=32
        makefile=Makefile32
        prefix=/mingw32
        cc=gcc
        packages=(
            gcc
            gcc-libs
            libiconv
            libwinpthread
            zlib
        )
        archive_base=https://repo.msys2.org/mingw/mingw32
        archive_packages=(
            mingw-w64-i686-libxml2-2.15.4-3-any.pkg.tar.zst
            mingw-w64-i686-libogg-1.3.5-1-any.pkg.tar.zst
            mingw-w64-i686-libpng-1.6.59-2-any.pkg.tar.zst
            mingw-w64-i686-libvorbis-1.3.7-3-any.pkg.tar.zst
            mingw-w64-i686-vulkan-loader-1~1.4.363.0-1-any.pkg.tar.zst
            mingw-w64-i686-SDL2-2.32.10-1-any.pkg.tar.zst
            mingw-w64-i686-sdl12-compat-1.2.74-1-any.pkg.tar.zst
            mingw-w64-i686-libmad-0.15.1b-5-any.pkg.tar.zst
            mingw-w64-i686-libmikmod-3.3.13-1-any.pkg.tar.zst
            mingw-w64-i686-flac-1.5.0-2-any.pkg.tar.zst
            mingw-w64-i686-SDL_mixer-1.2.12-9-any.pkg.tar.zst
        )
        dlls=(
            SDL.dll
            SDL2.dll
            libSDL_mixer-1-2-0.dll
            libgcc_s_dw2-1.dll
            libiconv-2.dll
            libmad-0.dll
            libogg-0.dll
            libpng16-16.dll
            libstdc++-6.dll
            libvorbis-0.dll
            libvorbisfile-3.dll
            libwinpthread-1.dll
            libxml2-16.dll
            libz-1.dll
            zlib1.dll
        )
        ;;
    MINGW64)
        arch=64
        makefile=Makefile64
        prefix=/mingw64
        cc=gcc
        packages=(
            gcc
            gcc-libs
            flac
            libiconv
            libmad
            libogg
            libpng
            libvorbis
            libwinpthread
            libxml2
            sdl3
            sdl2-compat
            sdl12-compat
            zlib
        )
        archive_base=https://repo.msys2.org/mingw/mingw64
        archive_packages=(
            mingw-w64-x86_64-libmikmod-3.3.16-1-any.pkg.tar.zst
            mingw-w64-x86_64-SDL_mixer-1.2.12-10-any.pkg.tar.zst
        )
        dlls=(
            SDL.dll
            SDL2.dll
            SDL3.dll
            libSDL_mixer-1-2-0.dll
            libFLAC.dll
            libgcc_s_seh-1.dll
            libiconv-2.dll
            libmad-0.dll
            libmikmod-3.dll
            libogg-0.dll
            libpng16-16.dll
            libstdc++-6.dll
            libvorbis-0.dll
            libvorbisfile-3.dll
            libwinpthread-1.dll
            libxml2-16.dll
            libz-1.dll
            zlib1.dll
        )
        ;;
    CLANGARM64)
        arch=arm64
        makefile=MakefileARM64
        prefix=/clangarm64
        cc=clang
        packages=(
            clang
            libc++
            flac
            libiconv
            libmad
            libmikmod
            libogg
            libpng
            libvorbis
            libwinpthread
            libxml2
            sdl3
            sdl2-compat
            sdl12-compat
            SDL_mixer
            zlib
        )
        archive_base=
        archive_packages=()
        dlls=(
            SDL.dll
            SDL2.dll
            SDL3.dll
            libSDL_mixer-1-2-0.dll
            libFLAC.dll
            libc++.dll
            libiconv-2.dll
            libmad-0.dll
            libmikmod-3.dll
            libogg-0.dll
            libpng16-16.dll
            libvorbis-0.dll
            libvorbisfile-3.dll
            libwinpthread-1.dll
            libxml2-16.dll
            libz-1.dll
            zlib1.dll
        )
        ;;
    *)
        usage >&2
        die "run this from a MINGW32, MINGW64, or CLANGARM64 shell"
        ;;
esac

build_root="$repo/build/msys2"
stage="$build_root/$arch/Daten"
cache="$build_root/cache"
deps_stamp="$build_root/$arch/.deps-ok"
object_stamp="$build_root/.object-arch"

if [ -n "${JOBS:-}" ]; then
    jobs="$JOBS"
elif command -v nproc >/dev/null 2>&1; then
    jobs="$(nproc)"
else
    jobs=4
fi

data_urls=(
    https://ftp.fau.de/gentoo/distfiles/59/ultima4.zip
    https://mirror.dogado.de/gentoo/distfiles/59/ultima4.zip
    https://ftp.halifax.rwth-aachen.de/gentoo/distfiles/59/ultima4.zip
)

deps_ready() {
    [ -f "$deps_stamp" ] || return 1
    command -v "$cc" >/dev/null 2>&1 || return 1
    return 0
}

install_deps() {
    local package
    local files=()

    echo "==> Installing dependencies for $MSYSTEM"
    pacman -S --needed --noconfirm make curl pactoys
    pacboy -S --needed --noconfirm "${packages[@]}"

    if [ "${#archive_packages[@]}" -gt 0 ]; then
        mkdir -p "$cache"
        for package in "${archive_packages[@]}"; do
            if [ ! -f "$cache/$package" ]; then
                echo "==> Downloading $package"
                curl -fL --retry 3 --connect-timeout 15 \
                    -o "$cache/$package.part" "$archive_base/$package"
                mv -f "$cache/$package.part" "$cache/$package"
            fi
            files+=("$cache/$package")
        done
        pacman -U --needed --noconfirm "${files[@]}"
    fi

    mkdir -p "$build_root/$arch"
    : > "$deps_stamp"
}

prepare_build() {
    local old_arch=

    if ! deps_ready; then
        install_deps
    fi

    if [ -f "$object_stamp" ]; then
        old_arch="$(<"$object_stamp")"
    fi

    if [ "$old_arch" != "$arch" ]; then
        echo "==> Removing object files from another architecture"
        make -C "$src" -f "$makefile" clean >/dev/null 2>&1 || true
        rm -f "$src"/*.exe
        rm -f "$src/.depends"
        mkdir -p "$build_root"
        printf '%s\n' "$arch" > "$object_stamp"
    fi
}

file_size() {
    wc -c < "$1" | tr -d '[:space:]'
}

valid_ultima4() {
    [ -f "$1" ] && [ "$(file_size "$1")" = "529099" ]
}

download_ultima4() {
    local dest="$cache/ultima4.zip"
    local url

    if valid_ultima4 "$dest"; then
        return 0
    fi

    rm -f "$dest"
    mkdir -p "$cache"
    for url in "${data_urls[@]}"; do
        echo "==> Downloading ultima4.zip"
        if curl -fL --retry 3 --connect-timeout 15 \
            -o "$dest.part" "$url" && valid_ultima4 "$dest.part"
        then
            mv -f "$dest.part" "$dest"
            return 0
        fi
        rm -f "$dest.part"
    done

    return 1
}

stage_ultima4() {
    local zip="$cache/ultima4.zip"
    local candidate

    for candidate in "$repo/ultima4.zip" "$repo/src/ultima4.zip"; do
        if valid_ultima4 "$candidate"; then
            cp -a "$candidate" "$stage/ultima4.zip"
            return 0
        fi
    done

    if ! valid_ultima4 "$zip"; then
        download_ultima4 || die "could not download ultima4.zip"
    fi
    cp -a "$zip" "$stage/ultima4.zip"
}

stage_bundle() {
    local dll
    local file
    local exes=("$src"/*.exe)

    [ "${#exes[@]}" -gt 0 ] || die "build produced no executables"

    echo "==> Staging local test copy in $stage"
    rm -rf "$stage"
    mkdir -p "$stage/conf/dtd"
    mkdir -p "$stage/graphics"
    mkdir -p "$stage/music"
    mkdir -p "$stage/sound"

    cp -a "${exes[@]}" "$stage/"

    for dll in "${dlls[@]}"; do
        file="$prefix/bin/$dll"
        [ -f "$file" ] || die "missing runtime DLL: $file"
        cp -a "$file" "$stage/"
    done

    cp -a "$repo"/conf/*.xml "$stage/conf/"
    cp -a "$repo"/conf/dtd/*.dtd "$stage/conf/dtd/"
    cp -a "$repo/graphics/ega" "$stage/graphics/"
    cp -a "$repo"/music/*.ogg "$stage/music/"
    cp -a "$repo"/sound/*.ogg "$stage/sound/"
    cp -a "$repo/talk" "$stage/"
    cp -a "$repo/xu4.cfg" "$stage/"
    cp -a "$src/xu4.ico" "$stage/"

    stage_ultima4
}

build_project() {
    prepare_build

    echo "==> Building $MSYSTEM ($makefile)"
    make -C "$src" -f "$makefile" .depends
    make -C "$src" -f "$makefile" -j"$jobs"

    stage_bundle
}

install_default_settings() {
    local appdata

    [ -n "${APPDATA:-}" ] || return 0
    command -v cygpath >/dev/null 2>&1 || return 0

    appdata="$(cygpath -u "$APPDATA")"
    if [ ! -f "$appdata/xu4/xu4.cfg" ]; then
        mkdir -p "$appdata/xu4"
        cp -f "$repo/xu4.cfg" "$appdata/xu4/xu4.cfg"
    fi
}

run_game() {
    local layout="${SDL12COMPAT_USE_KEYBOARD_LAYOUT:-1}"
    local scale="${SDL12COMPAT_SCALE_METHOD:-linear}"

    build_project
    install_default_settings

    echo "==> Starting $stage/u4.exe"
    (
        cd "$stage"
        export SDL12COMPAT_USE_KEYBOARD_LAYOUT="$layout"
        export SDL12COMPAT_SCALE_METHOD="$scale"
        ./u4.exe
    )
}

clean_project() {
    echo "==> Cleaning $MSYSTEM"
    make -C "$src" -f "$makefile" clean >/dev/null 2>&1 || true
    rm -f "$src"/*.exe
    rm -f "$src/.depends"
    rm -f "$object_stamp"
    rm -rf "$build_root/$arch"
}

case "$action" in
    deps)
        install_deps
        ;;
    build)
        build_project
        ;;
    run)
        run_game
        ;;
    clean)
        clean_project
        ;;
    *)
        usage >&2
        die "unknown action: $action"
        ;;
esac
