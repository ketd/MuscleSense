#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
read -r version build < <(python3 tools/ci/version.py)
(
  cd android
  ./gradlew --no-daemon --max-workers=3 :app:testDebugUnitTest :app:assembleDebug "$@"
)
apk=android/app/build/outputs/apk/debug/app-debug.apk
tools="$ANDROID_HOME/build-tools/35.0.0"
"$tools/apksigner" verify "$apk"
badging=$("$tools/aapt" dump badging "$apk")
grep -F "versionCode='$build' versionName='$version'" <<< "$badging"
python3 tools/ci/check_content.py "$apk" assets
mkdir -p dist
cp "$apk" "dist/MuscleSense-$version-android-debug.apk"
