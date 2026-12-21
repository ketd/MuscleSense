#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
read -r version build < <(python3 tools/ci/version.py)
mkdir -p dist
tmp=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/musclesense.XXXXXX")
trap 'rm -rf "$tmp"' EXIT

xcodebuild -version
if ! xcrun --sdk iphoneos metal --version; then
  xcodebuild -downloadComponent MetalToolchain
fi

(
  cd ios
  check() {
    local suite=$1
    shift
    xcrun swiftc -swift-version 6 "$@" "Tools/$suite.swift" -o "$tmp/$suite"
    "$tmp/$suite"
  }
  check VerifySchedule MuscleSense/PlanSchedule.swift
  check TrainingSessionChecks MuscleSense/{PlanSchedule,TrainingSession}.swift
  check SelfieFramingChecks MuscleSense/SelfieFraming.swift
  check CaptureCountdownChecks MuscleSense/CaptureCountdown.swift
  check FormRulesChecks MuscleSense/PoseMeter.swift
  check PoseChecks MuscleSense/{PoseMeter,PoseRecognition}.swift
  check RecordingChecks MuscleSense/{BodyData,RecordingJournal,RecordingLibrary}.swift
  check HealthMappingChecks MuscleSense/{BodyData,HealthMapping}.swift
  check BodyImportChecks MuscleSense/{BodyData,BodyImport,BodyImportReader,BodyImportXLSX}.swift
  check CoachAnswerChecks MuscleSense/CoachAnswer.swift
)

build_app() {
  local sdk=$1 platform=$2
  shift 2
  xcodebuild -quiet -project ios/MuscleSense.xcodeproj -scheme MuscleSense \
    -configuration Release -destination "generic/platform=$platform" \
    -derivedDataPath "$tmp/$sdk" "$@" build
  local app="$tmp/$sdk/Build/Products/Release-$sdk/MuscleSense.app"
  test "$(plutil -extract CFBundleShortVersionString raw "$app/Info.plist")" = "$version"
  test "$(plutil -extract CFBundleVersion raw "$app/Info.plist")" = "$build"
  test -s "$app/default.metallib"
  test -x "$app/MuscleSense"
}

build_app iphoneos iOS CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO
mkdir "$tmp/Payload"
mv "$tmp/iphoneos/Build/Products/Release-iphoneos/MuscleSense.app" "$tmp/Payload/"
ipa="dist/MuscleSense-$version-ios-unsigned.ipa"
ditto -c -k --keepParent "$tmp/Payload" "$ipa"
python3 tools/ci/check_content.py "$ipa" Payload/MuscleSense.app/content

build_app iphonesimulator 'iOS Simulator' ARCHS=arm64 ONLY_ACTIVE_ARCH=NO
sim="dist/MuscleSense-$version-ios-simulator.zip"
simapp="$tmp/iphonesimulator/Build/Products/Release-iphonesimulator/MuscleSense.app"
codesign --verify --strict "$simapp"
ditto -c -k --keepParent "$simapp" "$sim"
python3 tools/ci/check_content.py "$sim" MuscleSense.app/content
