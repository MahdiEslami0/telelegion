#!/bin/bash
# Builds the Android, iOS and macOS release files and uploads them to a
# draft GitHub release. Run from macOS after committing the version bump and
# pushing its tag (the tag starts the Windows build in GitHub Actions, which
# publishes the draft once every platform's file is attached).
#
#   tool/release.sh path/to/release-notes.md
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
APP="$ROOT/app"
NOTES=${1:?usage: tool/release.sh release-notes.md}
REPO=MahdiEslami0/telelegion
V=$(grep '^version:' "$APP/pubspec.yaml" | sed 's/version: //; s/+.*//')
TAG="v$V"
DIST="$ROOT/dist/$TAG"

git -C "$ROOT" ls-remote --exit-code --tags origin "refs/tags/$TAG" >/dev/null \
  || { echo "Push the $TAG tag first."; exit 1; }

echo "Building $TAG into $DIST"
rm -rf "$DIST"; mkdir -p "$DIST"
cd "$APP"
flutter test

# Android: per-ABI APKs share one version code with the universal APK.
flutter build apk --release --split-per-abi -P force-version-code-ignoring-abi=true
for abi in arm64-v8a armeabi-v7a x86_64; do
  cp "build/app/outputs/flutter-apk/app-$abi-release.apk" "$DIST/Telelegion-$V-android-$abi.apk"
done
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk "$DIST/Telelegion-$V-android-universal.apk"

# iOS: unsigned IPA for sideloading.
flutter build ios --release --no-codesign
TMP=$(mktemp -d)
mkdir -p "$TMP/ipa/Payload" && cp -R build/ios/iphoneos/Runner.app "$TMP/ipa/Payload/"
(cd "$TMP/ipa" && zip -qry "$DIST/Telelegion-$V-ios-unsigned.ipa" Payload)

# macOS: DMG with an Applications shortcut.
flutter build macos --release
mkdir "$TMP/dmg"
ditto build/macos/Build/Products/Release/Telelegion.app "$TMP/dmg/Telelegion.app"
ln -s /Applications "$TMP/dmg/Applications"
hdiutil create -volname "Telelegion $V" -srcfolder "$TMP/dmg" -ov -format UDZO \
  "$DIST/Telelegion-$V-macos.dmg" >/dev/null
rm -rf "$TMP"

cd "$DIST"
shasum -a 256 Telelegion-* > SHA256SUMS.txt
FILES=(Telelegion-* SHA256SUMS.txt)

gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1 \
  || gh release create "$TAG" --repo "$REPO" --draft --verify-tag \
       --title "Telelegion $V" --notes-file "$NOTES"

# Upload until every file is on the release (uploads can drop midway).
for attempt in 1 2 3 4 5; do
  have=$(gh release view "$TAG" --repo "$REPO" --json assets \
           -q '.assets[] | select(.state == "uploaded") | .name' || true)
  missing=()
  for f in "${FILES[@]}"; do grep -qxF "$f" <<<"$have" || missing+=("$f"); done
  [ ${#missing[@]} -eq 0 ] && break
  echo "uploading (attempt $attempt): ${missing[*]}"
  gh release upload "$TAG" --repo "$REPO" --clobber "${missing[@]}" || sleep 10
done
[ ${#missing[@]} -eq 0 ] || { echo "Still missing: ${missing[*]}"; exit 1; }

echo "All files are on the $TAG draft. The Windows workflow publishes it."
