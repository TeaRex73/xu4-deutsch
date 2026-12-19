# Local macOS development builds

These helpers live in `apple-stuff/` and are for quick local testing.
They build the same app bundle as the release workflow, but skip the
dmg and embed the game data so the app is immediately runnable. They
are not a replacement for the release packages in GitHub Actions.

## Requirements

- macOS with Xcode 26 and its `MacOSX26.sdk` installed. Set `SDK` if
  the SDK is somewhere else.
- `cmake`, `curl` and `shasum`. The helper builds the pinned SDL,
  SDL_mixer, libpng, libogg and libvorbis libraries itself.
- Internet access the first time dependencies or `ultima4.zip` are
  fetched. A verified copy is cached in `src/ultima4.zip`.

## Quick start

Run from the repository root:

    apple-stuff/local.sh run

This builds the app bundle and starts it. Extra arguments are passed
to the game, for example:

    apple-stuff/local.sh run --verbose --skipintro

Build without starting the game:

    apple-stuff/local.sh build

Run non-interactive checks on the finished bundle:

    apple-stuff/local.sh test

Only build the pinned dependencies:

    apple-stuff/local.sh deps

Remove generated app content and cached build output:

    apple-stuff/local.sh clean

The cached `src/ultima4.zip` is kept by `clean`. Delete it manually if
you want to fetch the game data again.

## Result

The runnable app is:

    apple-stuff/source_folder/Ultima IV Deutsch.app

It is universal (arm64 and x86_64), ad-hoc signed and contains the
config, graphics, music, sound and game data. It uses the normal
`~/Library/Application Support/com.ticmanis.u4` folder for settings
and savegames, just like a release app. The dSYM is written to
`apple-stuff/out`.

Running the writable bundle adds debug logs under
`Contents/Resources/debug` and invalidates its ad-hoc signature. The
app still launches; only `codesign --verify` (or Gatekeeper on a
quarantined copy) complains. `local.sh build` and `local.sh clean`
restore the packaged state.

## Creating a dmg locally

`local.sh` intentionally does not create a dmg. To build one locally,
install `create-dmg` and run the release script directly:

    apple-stuff/build-app.sh

That package is not self-contained: it downloads `ultima4.zip` on
first start. `--with-data`, as used by `local.sh`, embeds the file and
must not be used for a published dmg.

## Environment

Set `SDK` to override the SDK, `DEPS_PREFIX` to reuse a different
dependency prefix, and `BUILD_DATE` to set the version shown by the
game:

    SDK=/path/to/MacOSX.sdk apple-stuff/local.sh build
