#!/usr/bin/env bash
# Builds the Android development APK from the command line.
#
# NuGet packages (Assets/Packages) are not in git. NuGetForUnity restores them
# when the editor loads, but a batch build on a fresh checkout stops at the
# compile errors first, so open the project once with -ignorecompilererrors to
# let the restore run, then build.
#
# Usage: scripts/android/build-apk.sh [apk path]   (default Builds/Android/YARG.apk)
# Set UNITY to the editor binary to override the one found from ProjectVersion.txt.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APK_PATH="${1:-Builds/Android/YARG.apk}"
UNITY_VERSION="$(sed -n 's/^m_EditorVersion: //p' "$REPO_ROOT/ProjectSettings/ProjectVersion.txt")"
UNITY="${UNITY:-/Applications/Unity/Hub/Editor/$UNITY_VERSION/Unity.app/Contents/MacOS/Unity}"
mkdir -p "$REPO_ROOT/Builds"

if [[ ! -d "$REPO_ROOT/Assets/Packages" ]]; then
    echo "== Restoring NuGet packages (log: Builds/nuget-restore.log)"
    "$UNITY" -batchmode -quit -ignorecompilererrors -projectPath "$REPO_ROOT" \
        -buildTarget Android -logFile "$REPO_ROOT/Builds/nuget-restore.log"
fi

echo "== Building $APK_PATH (log: Builds/android-build.log)"
"$UNITY" -batchmode -quit -projectPath "$REPO_ROOT" -buildTarget Android \
    -executeMethod Editor.Build.AndroidBuild.BuildApk -apkPath "$APK_PATH" \
    -logFile "$REPO_ROOT/Builds/android-build.log"
echo "Done: $APK_PATH"
