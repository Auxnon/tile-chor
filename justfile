# tile-chor's builds. The editor is a Petrichor64 app, so an Android build is
# the engine's Android library with these scripts baked in (`include_auto`).

engine_url := "https://github.com/Auxnon/petrichor64"

default:
    @just --list

# Build an installable APK of the editor: `just android` (release, the default)
# or `just android debug`. It lands in dist/.
#
# The engine comes from a clone of its own under .build/ (gitignored), at
# PETRICHOR_REF (default main), so the build can rename the app and allow
# rotation in that clone's Cargo.toml without touching a checkout you work in.
# The first build compiles the engine twice (once for this machine, to pack the
# scripts, once for the phone), which takes a while; later ones are incremental.
#
# Needs the Android SDK and NDK ($ANDROID_HOME, else ~/Android/Sdk or the macOS
# Android Studio default; the newest NDK under it, or $ANDROID_NDK_HOME), a JDK
# (keytool), `rustup target add aarch64-linux-android` and `cargo install
# cargo-apk`.
#
# Signing: TILE_CHOR_KEYSTORE (+ TILE_CHOR_KEYSTORE_PASSWORD) names the release
# key. Without one, a key is made at ~/.android/tile-chor-release.keystore and reused, so builds
# from this machine update each other on the phone. The GitHub release signs
# with the ANDROID_KEYSTORE secret; to share this key with it:
#   base64 -w0 ~/.android/tile-chor-release.keystore | gh secret set ANDROID_KEYSTORE
#   printf android | gh secret set ANDROID_KEYSTORE_PASSWORD
# Otherwise the two are different keys, and a phone must uninstall one build
# before it takes the other.
android profile="release":
    #!/usr/bin/env bash
    set -euo pipefail
    HERE="$PWD"
    ENGINE="$HERE/.build/petrichor64"
    REF="${PETRICHOR_REF:-main}"

    # ---- the engine clone, reset to REF each time
    if [ ! -d "$ENGINE/.git" ]; then
      mkdir -p "$HERE/.build"
      git clone -q "{{engine_url}}" "$ENGINE"
    fi
    git -C "$ENGINE" fetch -q origin
    git -C "$ENGINE" checkout -q -- Cargo.toml
    git -C "$ENGINE" checkout -q --detach "origin/$REF" 2>/dev/null || git -C "$ENGINE" checkout -q --detach "$REF"
    echo "engine $(git -C "$ENGINE" rev-parse --short HEAD) ($REF)"

    # ---- version: the tag on this commit (v0.1 -> 0.1), else the last tag plus
    # the commits since (0.1-3-gabc1234), else 0.0
    VER="$( (git describe --tags 2>/dev/null || true) | sed 's/^v//')"
    [ -n "$VER" ] || VER="0.0-g$(git rev-parse --short HEAD)"

    # ---- name the app and let it rotate (patching the clone only)
    python3 - "$ENGINE/Cargo.toml" "$VER" <<'PY'
    import re, sys
    path, ver = sys.argv[1:]
    s = open(path).read()
    s = s.replace('package = "com.makeavoy.petrichor64"', 'package = "com.makeavoy.tilechor"', 1)
    s = s.replace('apk_name = "petrichor64"', 'apk_name = "tile-chor"', 1)
    s = re.sub(r'(\[package\.metadata\.android\.application\]\n)label = "Petrichor64"',
               r'\1label = "tile-chor"', s, count=1)
    s += f'''
    # patched in by tile-chor's `just android`
    [package.metadata.android.application.activity]
    # Rotation is a resize, not a new activity: Android would otherwise tear the
    # activity down (and the engine's surface with it) on every turn.
    config_changes = "orientation|screenSize|screenLayout|smallestScreenSize|keyboard|keyboardHidden|navigation|uiMode|density"
    orientation = "fullUser"
    '''.replace("\n    ", "\n")
    # cargo-apk takes versionName and versionCode from the package version, which
    # has to be semver: 0.1 -> 0.1.0, 0.1-3-gabc -> 0.1.0-3-gabc
    m = re.match(r'(\d+)(?:\.(\d+))?(?:\.(\d+))?(.*)', ver)
    sem = "%s.%s.%s%s" % (m.group(1), m.group(2) or 0, m.group(3) or 0, m.group(4))
    s = re.sub(r'(?m)^version = "[^"]*"', 'version = "%s"' % sem, s, count=1)
    open(path, "w").write(s)
    PY

    # ---- SDK, NDK, JDK
    SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
    for d in "$SDK" "$HOME/Android/Sdk" "$HOME/Library/Android/sdk"; do
      if [ -n "$d" ] && [ -d "$d" ]; then SDK="$d"; break; fi
    done
    [ -d "$SDK" ] || { echo "no Android SDK (set ANDROID_HOME)"; exit 1; }
    NDK="${ANDROID_NDK_HOME:-$(ls -1d "$SDK"/ndk/* 2>/dev/null | sort -V | tail -1)}"
    [ -n "$NDK" ] && [ -d "$NDK" ] || { echo "no NDK under $SDK/ndk (set ANDROID_NDK_HOME)"; exit 1; }
    if ! command -v keytool >/dev/null; then
      JBR="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
      [ -d "$JBR" ] || { echo "no JDK: install one (keytool) or Android Studio"; exit 1; }
      export JAVA_HOME="$JBR" PATH="$JBR/bin:$PATH"
    fi
    command -v cargo-apk >/dev/null || { echo "needs: cargo install cargo-apk"; exit 1; }
    echo "SDK $SDK"
    echo "NDK $NDK"

    # cargo-apk wants platforms/android-<target_sdk_version>, within the NDK's
    # range; newer SDKs name theirs android-37.0. Without it, a shim SDK of
    # symlinks under .build/ supplies the name (as the engine's justfile does).
    TSDK="$(sed -n 's/^target_sdk_version *= *//p' "$ENGINE/Cargo.toml" | head -1 | tr -dc 0-9)"
    if [ -d "$SDK/platforms/android-$TSDK" ]; then
      export ANDROID_HOME="$SDK"
    else
      NEWEST="$(ls -1d "$SDK"/platforms/* | sort -V | tail -1)"
      SHIM="$HERE/.build/android-sdk-shim"
      echo "no platforms/android-$TSDK: shimming $(basename "$NEWEST")"
      rm -rf "$SHIM"; mkdir -p "$SHIM/platforms/android-$TSDK"
      for d in build-tools platform-tools ndk licenses; do
        [ -e "$SDK/$d" ] && ln -s "$SDK/$d" "$SHIM/$d"
      done
      for f in "$NEWEST"/*; do ln -s "$f" "$SHIM/platforms/android-$TSDK/$(basename "$f")"; done
      export ANDROID_HOME="$SHIM"
    fi
    # cargo-apk reads ANDROID_SDK_ROOT ahead of ANDROID_HOME when it's set (as on
    # GitHub's runners), which would skip the shim
    export ANDROID_SDK_ROOT="$ANDROID_HOME"
    export ANDROID_NDK_HOME="$NDK" ANDROID_NDK_ROOT="$NDK"

    # ---- the signing key
    if [ "{{profile}}" = "release" ]; then
      KS="${TILE_CHOR_KEYSTORE:-$HOME/.android/tile-chor-release.keystore}"
      PW="${TILE_CHOR_KEYSTORE_PASSWORD:-android}"
      if [ ! -f "$KS" ]; then
        echo "making a signing key at $KS"
        mkdir -p "$(dirname "$KS")"
        keytool -genkeypair -keystore "$KS" -storepass "$PW" -keypass "$PW" \
          -alias androiddebugkey -dname "CN=tile-chor,O=Petrichor64,C=US" \
          -keyalg RSA -keysize 2048 -validity 10000 >/dev/null
      fi
      export CARGO_APK_RELEASE_KEYSTORE="$KS" CARGO_APK_RELEASE_KEYSTORE_PASSWORD="$PW"
    fi

    # ---- bake the editor in: scripts/, assets/ and the icon, as in the overlay
    GAME="$HERE/.build/game"
    rm -rf "$GAME"; mkdir -p "$GAME"
    cp -r "$HERE/scripts" "$HERE/assets" "$HERE/icon.png" "$GAME/"
    rm -f "$GAME/scripts/ignore.lua"
    cd "$ENGINE"
    export TILE_CHOR_DIR="$HERE"
    cargo run --release --quiet -- pack "$GAME" auto.game.png

    FLAG=""; [ "{{profile}}" = "release" ] && FLAG="--release"
    cargo apk build --lib --features include_auto $FLAG
    APK="$(find "target/{{profile}}/apk" -name 'tile-chor.apk' | head -1)"
    mkdir -p "$HERE/dist"
    OUT="$HERE/dist/tile-chor-$VER.apk"
    cp "$APK" "$OUT"
    ls -la "$OUT"

# Install the newest APK from dist/ on the phone over adb, and start it.
android-install:
    #!/usr/bin/env bash
    set -euo pipefail
    APK="$(ls -1t dist/*.apk | head -1)"
    adb install -r "$APK"
    adb shell am start -n com.makeavoy.tilechor/android.app.NativeActivity
