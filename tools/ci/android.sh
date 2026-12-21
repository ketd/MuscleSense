#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
read -r version build < <(python3 tools/ci/version.py)
(
  cd android
  ./gradlew --no-daemon --max-workers=3 :app:testReleaseUnitTest :app:assembleRelease "$@"
)
apk=android/app/build/outputs/apk/release/app-release-unsigned.apk
tools="$ANDROID_HOME/build-tools/35.0.0"
"$tools/zipalign" -c -P 16 4 "$apk"
badging=$("$tools/aapt" dump badging "$apk")
grep -F "package: name='com.musclesense.android' versionCode='$build' versionName='$version'" <<< "$badging"
manifest=$("$tools/aapt" dump xmltree "$apk" AndroidManifest.xml)
if grep -E 'android:(debuggable|testOnly).*0xffffffff' <<< "$manifest"; then
  echo 'Release build is debuggable or limited to testing' >&2
  exit 1
fi
python3 tools/ci/check_content.py "$apk" assets
mkdir -p dist
cp "$apk" "dist/MuscleSense-$version-android-unsigned.apk"
