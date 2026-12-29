#!/bin/bash
# Builds Mindmic for release into build-release/.
#   ./release.sh                                          ad-hoc signed, for a quick look only
#   KEYCHAIN=file ./release.sh <certificate SHA-1>        free, with Mindmic's own certificate
#   ./release.sh "Developer ID Application: Name (TEAM)" <profile>  signed and checked by Apple
# Always use the same certificate. macOS ties permissions such as Accessibility to it,
# so with another one everybody has to grant them again.
# The profile is a name saved with: xcrun notarytool store-credentials
# REUSE_ARCHIVE=1 signs the last build again without compiling.
set -euo pipefail
cd "$(dirname "$0")"

IDENTITY="${1:--}"
PROFILE="${2:-}"
OUT=build-release
APP="$OUT/MindMic.app"
ARCHIVE="$OUT/mindmic.xcarchive"

mkdir -p "$OUT"
if [ -z "${REUSE_ARCHIVE:-}" ]; then
    rm -rf "$ARCHIVE"
    xcodebuild archive -project mindmic.xcodeproj -scheme mindmic -configuration Release \
        -archivePath "$ARCHIVE" -destination "generic/platform=macOS" \
        ${DERIVED_DATA:+-derivedDataPath "$DERIVED_DATA"} ${PACKAGES:+-clonedSourcePackagesDirPath "$PACKAGES"} \
        ARCHS=arm64 COMPILER_INDEX_STORE_ENABLE=NO CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO \
        > "$OUT/archive.log" 2>&1 || { grep "error:" "$OUT/archive.log" | sort -u; exit 1; }
fi
rm -rf "$APP" "$OUT/dmg" "$OUT"/*.dmg "$OUT"/*.zip "$OUT"/install.sh "$OUT"/checksums.txt
ditto "$ARCHIVE"/Products/Applications/*.app "$APP"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")

# The keychain group needs a provisioning profile, and the exception only matters in a sandbox.
# With either of them macOS does not open the app.
ENTITLEMENTS="$OUT/release.entitlements"
cp mindmic/mindmic.entitlements "$ENTITLEMENTS"
/usr/libexec/PlistBuddy -c "Delete :keychain-access-groups" "$ENTITLEMENTS"
/usr/libexec/PlistBuddy -c "Delete :com.apple.security.temporary-exception.mach-lookup.global-name" "$ENTITLEMENTS"

OPTIONS=(--force --sign "$IDENTITY" ${KEYCHAIN:+--keychain "$KEYCHAIN"})
# Only Apple's certificates have a team. Without one, the hardened runtime refuses the app's own frameworks.
[ -z "$PROFILE" ] || OPTIONS+=(--options runtime --timestamp)
# From the inside out.
find "$APP/Contents" -depth \( -name "*.xpc" -o -name "*.app" -o -name "*.dylib" -o -name "Autoupdate" \) -not -type l -print0 |
    while IFS= read -r -d '' part; do codesign "${OPTIONS[@]}" --preserve-metadata=entitlements "$part"; done
for framework in "$APP"/Contents/Frameworks/*.framework; do codesign "${OPTIONS[@]}" "$framework"; done
codesign "${OPTIONS[@]}" --entitlements "$ENTITLEMENTS" "$APP"
codesign --verify --deep --strict "$APP"

NAME="MindMic-$VERSION"
[ "$IDENTITY" = "-" ] && NAME="$NAME-adhoc"
if [ -n "$PROFILE" ]; then
    ditto -c -k --keepParent "$APP" "$OUT/notarize.zip"
    xcrun notarytool submit "$OUT/notarize.zip" --keychain-profile "$PROFILE" --wait
    xcrun stapler staple "$APP"
    rm "$OUT/notarize.zip"
fi
ditto -c -k --sequesterRsrc --keepParent "$APP" "$OUT/$NAME.zip"

mkdir "$OUT/dmg"
ditto "$APP" "$OUT/dmg/MindMic.app"
cp LICENSE "$OUT/dmg/LICENSE.txt"
[ -n "$PROFILE" ] || cp first-launch.txt "$OUT/dmg/Read me first.txt"
ln -s /Applications "$OUT/dmg/Applications"
hdiutil create -quiet -srcfolder "$OUT/dmg" -volname MindMic -fs HFS+ -format UDBZ "$OUT/$NAME.dmg"
rm -rf "$OUT/dmg"
if [ -n "$PROFILE" ]; then
    codesign --force --timestamp --sign "$IDENTITY" "$OUT/$NAME.dmg"
    xcrun notarytool submit "$OUT/$NAME.dmg" --keychain-profile "$PROFILE" --wait
    xcrun stapler staple "$OUT/$NAME.dmg"
    spctl --assess --type open --context context:primary-signature "$OUT/$NAME.dmg"
fi

# The installer only accepts this exact download, signed with this certificate.
if [ "$IDENTITY" != "-" ]; then
    (cd "$OUT" && codesign -d --extract-certificates=leaf MindMic.app 2>/dev/null)
    CERTIFICATE=$(shasum -a 1 "$OUT/leaf0" | cut -d' ' -f1)
    rm "$OUT"/leaf*
    SHA256=$(shasum -a 256 "$OUT/$NAME.zip" | cut -d' ' -f1)
    sed -e "s/@VERSION@/$VERSION/g" -e "s/@SHA256@/$SHA256/" -e "s/@CERTIFICATE@/$CERTIFICATE/" install.template.sh > "$OUT/install.sh"
fi
(cd "$OUT" && shasum -a 256 MindMic-* > checksums.txt && cat checksums.txt)
