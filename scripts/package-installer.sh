#!/bin/bash
set -euo pipefail

if [[ $# != 2 || ${INSTALLER_SIGNING_IDENTITY:-} != 'Developer ID Installer:'* ]]; then
  echo 'Usage: INSTALLER_SIGNING_IDENTITY="Developer ID Installer: …" scripts/package-installer.sh EyeSaver.app output.pkg' >&2
  exit 2
fi

root=$(cd "$(dirname "$0")/.." && pwd)
app=$(cd "$1" && pwd)
output="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
if [[ "$output" != *.pkg || -e "$output" || -L "$output" ]]; then
  echo "Choose a new .pkg output path." >&2
  exit 2
fi
"$root/scripts/verify-bundle.sh" "$app"
signature=$(/usr/bin/codesign -dvv "$app" 2>&1)
if ! /usr/bin/grep -q '^Authority=Developer ID Application:' <<< "$signature"; then
  echo "The installer requires a Developer ID Application signed bundle." >&2
  exit 1
fi
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/payload"
/usr/bin/ditto "$app" "$work/payload/EyeSaver.app"
/usr/bin/pkgbuild --analyze --root "$work/payload" "$work/components.plist"
/usr/bin/plutil -replace 0.BundleIsRelocatable -bool false "$work/components.plist"
/usr/bin/pkgbuild --root "$work/payload" --component-plist "$work/components.plist" \
  --identifier local.eyesaver.pkg --version "$version" --install-location /Applications \
  --scripts "$root/scripts/installer" "$work/EyeSaver-component.pkg"
/usr/bin/productbuild --distribution "$root/scripts/installer/Distribution.xml" --package-path "$work" \
  --sign "$INSTALLER_SIGNING_IDENTITY" --timestamp "$output"
/usr/sbin/pkgutil --check-signature "$output"
