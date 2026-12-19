#!/bin/sh
#
# Quick local macOS build and test helper.
#
# Builds the same app bundle as the release script, but skips the dmg
# and embeds the locally cached game data, so the result is ready to
# run without downloading anything on first start.
#
# Settings and savegames go to the normal user location, exactly as
# with the release app.
#
# Usage: apple-stuff/local.sh <action> [game args]
#
# Actions:
#   deps    download/build the pinned dependencies
#   build   build the app bundle and embed ultima4.zip
#   run     build, then start the app (extra args go to u4)
#   test    build, then run non-interactive bundle checks
#   clean   remove generated app content and local test state
#
# Environment overrides:
#   SDK, DEPS_PREFIX, BUILD_DATE
#
set -eu

note() { printf '==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

usage() {
    cat <<'EOF'
Usage: apple-stuff/local.sh <action> [game args]

Actions:
  deps    download/build the pinned dependencies
  build   build the app bundle and embed ultima4.zip
  run     build, then start the app (extra args go to u4)
  test    build, then run non-interactive bundle checks
  clean   remove generated app content and local test state

Result:
  apple-stuff/source_folder/Ultima IV Deutsch.app

Release packages are still built by the GitHub Actions workflows.
EOF
}

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
name="Ultima IV Deutsch"
app="$here/source_folder/$name.app"
res="$app/Contents/Resources"
exe="$app/Contents/MacOS/u4"
deps_prefix=${DEPS_PREFIX:-$here/build/deps/prefix}
data="$root/src/ultima4.zip"
data_size=529099
data_sha=94aa748cfa1d0e7aa2e518abebb994f3c18acf7edb78c3bd37cd0a4404e6ba74
sdk_default=/Applications/Xcode_26.app/Contents/Developer/Platforms
sdk_default="$sdk_default/MacOSX.platform/Developer/SDKs/MacOSX26.sdk"
sdk=${SDK:-$sdk_default}

export SDK="$sdk"
export DEPS_PREFIX="$deps_prefix"
# A local build does not need an API query about newer dependency pins.
export SKIP_DEPS_UPDATE_CHECK=1

action=${1:-}
[ -n "$action" ] || { usage; exit 1; }
shift

case "$action" in
    -h|--help|help)
        usage
        exit 0
        ;;
esac

valid_data() {
    [ -f "$1" ] || return 1
    [ "$(wc -c < "$1" | tr -d '[:space:]')" = "$data_size" ] || return 1
    [ "$(shasum -a 256 "$1" | cut -d' ' -f1)" = "$data_sha" ] || return 1
}

ensure_data() {
    if valid_data "$data"; then
        return 0
    fi

    note "download ultima4.zip"
    mkdir -p "$(dirname "$data")"
    for url in \
        https://ultima.thatfleminggent.com/ultima4.zip \
        https://ftp.fau.de/gentoo/distfiles/59/ultima4.zip \
        https://mirror.dogado.de/gentoo/distfiles/59/ultima4.zip \
        https://ftp.halifax.rwth-aachen.de/gentoo/distfiles/59/ultima4.zip
    do
        if curl -fsSL --retry 3 --connect-timeout 15 \
            -o "$data.part" "$url" && valid_data "$data.part"
        then
            mv -f "$data.part" "$data"
            return 0
        fi
        rm -f "$data.part"
    done
    die "could not download verified ultima4.zip"
}

ensure_deps() {
    if [ ! -f "$deps_prefix/.build-stamp" ]; then
        note "build dependencies"
        "$here/build-deps.sh"
    fi
    for f in \
        bin/sdl-config \
        include/SDL/SDL_mixer.h \
        lib/libpng16.dylib \
        lib/libSDL_mixer.dylib
    do
        if [ ! -f "$deps_prefix/$f" ]; then
            printf 'error: missing dependency: %s\n' "$deps_prefix/$f" >&2
            printf 'hint: build-deps.sh --clean, then local.sh deps\n' >&2
            exit 1
        fi
    done
}

build_project() {
    ensure_deps
    ensure_data
    note "build local app bundle"
    # --with-data is for local testing only; release dmg files download
    # ultima4.zip on first start instead of embedding it.
    "$here/build-app.sh" --no-dmg --with-data
}

run_game() {
    build_project
    note "starting $app"
    ( cd "$res" && "$exe" "$@" )
}

test_project() {
    build_project
    note "smoke test"

    help=$(cd "$res" && "$exe" --help)
    if ! printf '%s\n' "$help" | grep -q \
        'xu4: Ultima IV Neu Geschaffen und auf Deutsch'
    then
        die "u4 --help did not print the expected banner"
    fi
    # A writable bundle gets debug logs from that run; drop them
    # again so the signature check below sees the packaged tree.
    rm -rf "$res/debug"

    [ -f "$app/Contents/Info.plist" ] || die "Info.plist missing"
    [ -d "$app/Contents/Frameworks" ] || die "Frameworks missing"
    for f in \
        conf/config.xml \
        graphics/ega \
        music \
        sound \
        mirrors.txt \
        ultima4.zip
    do
        [ -e "$res/$f" ] || die "bundle resource missing: $f"
    done
    if ! unzip -l "$res/ultima4.zip" | grep -q 'AVATAR.EXE'
    then
        die "AVATAR.EXE missing from ultima4.zip"
    fi
    if ! codesign --verify --deep --strict "$app" >/dev/null 2>&1
    then
        die "app signature is invalid"
    fi
    archs=$(lipo -archs "$exe")
    case $archs in
        *arm64*x86_64*|*x86_64*arm64*) ;;
        *) die "u4 is not universal: $archs" ;;
    esac

    note "smoke test passed"
}

clean_project() {
    note "clean local test state"
    "$here/build-app.sh" --clean
    rm -f "$data.part"
}

case "$action" in
    deps)
        [ "$#" -eq 0 ] || die "deps takes no arguments (try --help)"
        ensure_deps
        ;;
    build)
        [ "$#" -eq 0 ] || die "build takes no arguments (try --help)"
        build_project
        ;;
    run)
        run_game "$@"
        ;;
    test)
        [ "$#" -eq 0 ] || die "test takes no arguments (try --help)"
        test_project
        ;;
    clean)
        [ "$#" -eq 0 ] || die "clean takes no arguments (try --help)"
        clean_project
        ;;
    *)
        usage >&2
        die "unknown action: $action"
        ;;
esac
