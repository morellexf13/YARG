#!/usr/bin/env bash
# Builds or downloads the arm64-v8a native libraries YARG needs on Android and
# puts them in Assets/Plugins/Android/libs/arm64-v8a, where Unity picks them up
# for Android player builds.
#
# Needs: an Android NDK (r27+), CMake 3.25+, Ninja, curl, unzip.
# The NDK is found from ANDROID_NDK_HOME, or from the NDK that Unity's Android
# Build Support module installs next to the editor.
#
# Usage: scripts/android/build-native-libs.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="$REPO_ROOT/Assets/Plugins/Android/libs/arm64-v8a"
WORK_DIR="$REPO_ROOT/Native/build/android"
UNITY_VERSION="$(sed -n 's/^m_EditorVersion: //p' "$REPO_ROOT/ProjectSettings/ProjectVersion.txt")"
API_LEVEL=25
SQLITE_VERSION=3500400  # 3.50.4
SQLITE_YEAR=2025

find_ndk() {
    if [[ -n "${ANDROID_NDK_HOME:-}" && -d "$ANDROID_NDK_HOME" ]]; then
        echo "$ANDROID_NDK_HOME"; return
    fi
    local candidates=(
        "/Applications/Unity/Hub/Editor/$UNITY_VERSION/PlaybackEngines/AndroidPlayer/NDK"
        "$HOME/Unity/Hub/Editor/$UNITY_VERSION/Editor/Data/PlaybackEngines/AndroidPlayer/NDK"
        "/c/Program Files/Unity/Hub/Editor/$UNITY_VERSION/Editor/Data/PlaybackEngines/AndroidPlayer/NDK"
    )
    for c in "${candidates[@]}"; do
        if [[ -d "$c" ]]; then echo "$c"; return; fi
    done
    echo "Could not find the Android NDK. Install Unity $UNITY_VERSION with Android Build Support, or set ANDROID_NDK_HOME." >&2
    exit 1
}

export ANDROID_NDK_HOME="$(find_ndk)"
case "$(uname -s)" in
    Darwin) HOST_TAG=darwin-x86_64 ;;
    Linux) HOST_TAG=linux-x86_64 ;;
    *) HOST_TAG=windows-x86_64 ;;
esac
TOOLCHAIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/$HOST_TAG"
CC="$TOOLCHAIN/bin/aarch64-linux-android$API_LEVEL-clang"
CXX="$TOOLCHAIN/bin/aarch64-linux-android$API_LEVEL-clang++"
# 16 KB page alignment is required by Google Play for Android 15+ devices.
LDFLAGS_16K="-Wl,-z,max-page-size=16384"

echo "Using NDK: $ANDROID_NDK_HOME"
mkdir -p "$OUT_DIR" "$WORK_DIR"

# 1. yarg_audio (this repo's native audio library)
echo "== Building yarg_audio"
cmake --preset android-arm64 -S "$REPO_ROOT/Native/YargAudio"
cmake --build "$REPO_ROOT/Native/YargAudio/build/android-arm64" --config Release
cp "$REPO_ROOT/Native/YargAudio/build/android-arm64/libyarg_audio.so" "$OUT_DIR/"

# 2. STB2CSharp (image decoding, from YARG.Core). IL2CPP resolves
#    [DllImport("STB2CSharp")] to libSTB2CSharp.so.
echo "== Building STB2CSharp"
"$CXX" -O2 -fPIC -shared $LDFLAGS_16K -static-libstdc++ \
    "$REPO_ROOT/YARG.Core/STB2CSharp/STB2CSharp.cpp" \
    -o "$OUT_DIR/libSTB2CSharp.so"

# 3. SQLite (scores and career saves). Apps can't link the system SQLite,
#    so build the public-domain amalgamation.
echo "== Building SQLite $SQLITE_VERSION"
SQLITE_ZIP="$WORK_DIR/sqlite-amalgamation-$SQLITE_VERSION.zip"
if [[ ! -f "$SQLITE_ZIP" ]]; then
    curl -fL "https://www.sqlite.org/$SQLITE_YEAR/sqlite-amalgamation-$SQLITE_VERSION.zip" -o "$SQLITE_ZIP"
fi
unzip -oq "$SQLITE_ZIP" -d "$WORK_DIR"
"$CC" -O2 -fPIC -shared $LDFLAGS_16K \
    -DSQLITE_THREADSAFE=1 -DSQLITE_ENABLE_FTS5 -DSQLITE_DEFAULT_FOREIGN_KEYS=1 \
    "$WORK_DIR/sqlite-amalgamation-$SQLITE_VERSION/sqlite3.c" \
    -o "$OUT_DIR/libsqlite3.so"

# 4. BASS and add-ons (un4seen). Prebuilt Android binaries. BASS is free for
#    non-commercial use; a commercial release needs a license from un4seen.
echo "== Downloading BASS for Android"
for pkg in bass24 bassmix24 bass_fx24 bassopus24; do
    zip="$WORK_DIR/$pkg-android.zip"
    if [[ ! -f "$zip" ]]; then
        if [[ "$pkg" == bass_fx24 ]]; then
            url="https://www.un4seen.com/files/z/0/bass_fx24-android.zip"
        else
            url="https://www.un4seen.com/files/$pkg-android.zip"
        fi
        curl -fL "$url" -o "$zip"
    fi
    unzip -oq "$zip" -d "$WORK_DIR/$pkg"
    find "$WORK_DIR/$pkg" -path '*arm64-v8a/*.so' -exec cp {} "$OUT_DIR/" \;
done

echo
echo "Done. Libraries in $OUT_DIR:"
ls -1 "$OUT_DIR"
for lib in libbass.so libbassmix.so libbass_fx.so libbassopus.so libyarg_audio.so libSTB2CSharp.so libsqlite3.so; do
    [[ -f "$OUT_DIR/$lib" ]] || { echo "MISSING: $lib" >&2; exit 1; }
done
