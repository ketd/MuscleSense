#!/usr/bin/env bash
# Sign only a verified Release build, using the long-lived MuscleSense certificate.
set -euo pipefail
export LC_ALL=C
: "${ANDROID_KEYSTORE:?Missing keystore path}"
: "${ANDROID_KEYSTORE_PASSWORD:?Missing keystore password}"
version=$1
directory=$2
tools="$ANDROID_HOME/build-tools/35.0.0"
unsigned="$directory/MuscleSense-$version-android-unsigned.apk"
signed="$directory/MuscleSense-$version-android.apk"
certificate=319a521bbef50e4da55f658f79a1950be2d76a0a15213d9debc0657cae02d9d6

"$tools/zipalign" -c -P 16 4 "$unsigned"
badging=$("$tools/aapt" dump badging "$unsigned")
grep -F "package: name='com.musclesense.android'" <<< "$badging" | grep -F "versionName='$version'"
manifest=$("$tools/aapt" dump xmltree "$unsigned" AndroidManifest.xml)
if grep -E 'android:(debuggable|testOnly).*0xffffffff' <<< "$manifest"; then
  echo 'Refusing to sign a debug or test APK' >&2
  exit 1
fi

"$tools/apksigner" sign --ks "$ANDROID_KEYSTORE" --ks-type PKCS12 \
  --ks-key-alias musclesense --ks-pass env:ANDROID_KEYSTORE_PASSWORD \
  --v4-signing-enabled false --out "$signed" "$unsigned"
unset ANDROID_KEYSTORE_PASSWORD
details=$("$tools/apksigner" verify --verbose --print-certs "$signed")
actual=$(awk '/^Signer #[0-9]+ certificate SHA-256 digest:/ {print $NF}' <<< "$details")
if [[ "$actual" != "$certificate" ]]; then
  echo 'APK did not match the MuscleSense release certificate' >&2
  exit 1
fi
"$tools/zipalign" -c -P 16 4 "$signed"
echo "Verified Android release certificate SHA-256 $actual"
